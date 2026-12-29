'use strict';

require('dotenv').config();

const express = require('express');
const cors = require('cors');
const admin = require('firebase-admin');
const {
  sendPasswordResetEmail,
  sendContactProblemEmail,
  sendProofOfPaymentEmail,
} = require('./mailer');

const app = express();
app.use(cors());
app.use(express.json({ limit: '10mb' }));

// Optional Firebase Admin initialization (enables reset link generation +
// Firestore `mail_outbox` background worker for Spark-plan apps).
let db = null;
let auth = null;
try {
  if (process.env.FIREBASE_SERVICE_ACCOUNT_JSON) {
    const serviceAccount = JSON.parse(process.env.FIREBASE_SERVICE_ACCOUNT_JSON);
    admin.initializeApp({
      credential: admin.credential.cert(serviceAccount),
    });
  } else if (process.env.GOOGLE_APPLICATION_CREDENTIALS) {
    admin.initializeApp({
      credential: admin.credential.applicationDefault(),
    });
  }
  if (admin.apps.length > 0) {
    db = admin.firestore();
    auth = admin.auth();
    console.log('Firebase Admin initialized.');
  }
} catch (err) {
  console.warn('Firebase Admin not initialized:', err.message);
}

// Optional API key check
function checkApiKey(req, res, next) {
  const expected = process.env.MAILER_API_KEY;
  if (!expected) return next();
  if (req.headers['x-api-key'] !== expected) {
    return res.status(401).json({ ok: false, error: 'Unauthorized' });
  }
  return next();
}

app.get('/health', (_req, res) => {
  res.json({
    ok: true,
    smtpConfigured: Boolean(process.env.GMAIL_USER && process.env.GMAIL_APP_PASSWORD),
    smtpHost: process.env.SMTP_HOST || 'smtp.gmail.com',
    smtpPort: Number(process.env.SMTP_PORT || 465),
    firebaseAdminReady: Boolean(db),
  });
});

// 1) Automated password reset mailer
app.post('/api/send-password-reset', checkApiKey, async (req, res) => {
  try {
    const email = String(req.body.email || '').trim().toLowerCase();
    const username = String(req.body.username || '').trim();
    if (!email || !email.includes('@')) {
      return res.status(400).json({ ok: false, error: 'Valid email is required.' });
    }

    let resetLink = null;
    if (auth) {
      try {
        resetLink = await auth.generatePasswordResetLink(email);
      } catch (err) {
        if (err.code === 'auth/user-not-found') {
          return res.status(404).json({
            ok: false,
            error: 'Email address does not match any registered account.',
          });
        }
        console.warn('generatePasswordResetLink fallback:', err.message);
      }
    }

    await sendPasswordResetEmail({ toEmail: email, username, resetLink });

    // Record reset status in Firestore if Admin SDK is active.
    if (db && req.body.uid && req.body.accountType) {
      const col = req.body.accountType === 'advertiser' ? 'advertisers' : 'members';
      await db.collection(col).doc(String(req.body.uid)).set(
        {
          passwordResetStatus: 'Email sent via Gmail SMTP',
          lastPasswordResetAt: admin.firestore.FieldValue.serverTimestamp(),
        },
        { merge: true }
      );
    }

    return res.json({ ok: true, message: 'Password reset instructions sent.' });
  } catch (err) {
    console.error('send-password-reset failed:', err.message);
    return res.status(500).json({ ok: false, error: 'Failed to send reset email.' });
  }
});

// 2) Contact / Problem report mailer -> salistings123problems@gmail.com
app.post('/api/send-contact-report', checkApiKey, async (req, res) => {
  try {
    const username = String(req.body.username || '').trim();
    let registeredEmail = String(req.body.registeredEmail || '').trim();
    const message = String(req.body.message || '').trim();

    if (!message) {
      return res.status(400).json({ ok: false, error: 'Problem message is required.' });
    }

    // If Admin SDK is configured and email wasn't supplied, pull from usernames/{username}.
    if (db && username && !registeredEmail) {
      const doc = await db.collection('usernames').doc(username.toLowerCase()).get();
      if (doc.exists) {
        registeredEmail = doc.data().email || '';
      }
    }

    await sendContactProblemEmail({ username, registeredEmail, message });
    return res.json({ ok: true, message: 'Mail sent.' });
  } catch (err) {
    console.error('send-contact-report failed:', err.message);
    return res.status(500).json({ ok: false, error: 'Failed to send report email.' });
  }
});

// 3) Background Proof of Payment mailer -> salistings123payments@gmail.com
//    NEVER expose the recipient email address in the response!
app.post('/api/send-proof-of-payment', checkApiKey, async (req, res) => {
  try {
    const username = String(req.body.username || '').trim();
    const registeredEmail = String(req.body.registeredEmail || '').trim();
    const accountType = String(req.body.accountType || 'member').trim();
    const fileName = String(req.body.fileName || 'proof_of_payment.pdf').trim();
    const pdfBase64 = String(req.body.pdfBase64 || '').trim();
    const note = String(req.body.note || '').trim();

    if (!pdfBase64) {
      return res.status(400).json({ ok: false, error: 'PDF file data is required.' });
    }

    await sendProofOfPaymentEmail({
      username,
      registeredEmail,
      accountType,
      fileName,
      pdfBase64,
      note,
    });

    // Deliberately generic confirmation — never expose recipient email.
    return res.json({ ok: true, message: 'Mail sent.' });
  } catch (err) {
    console.error('send-proof-of-payment failed:', err.message);
    return res.status(500).json({ ok: false, error: 'Failed to send Proof of Payment.' });
  }
});

// Optional Firestore `mail_outbox` worker (for Spark-plan clients that queue
// mail docs directly into Firestore without hitting the HTTP endpoint).
async function processOutbox() {
  if (!db) return;
  try {
    const snap = await db
      .collection('mail_outbox')
      .where('status', '==', 'queued')
      .limit(10)
      .get();

    for (const doc of snap.docs) {
      const data = doc.data();
      try {
        if (data.type === 'password_reset') {
          let resetLink = null;
          if (auth && data.email) {
            try {
              resetLink = await auth.generatePasswordResetLink(data.email);
            } catch (_) {}
          }
          await sendPasswordResetEmail({
            toEmail: data.email,
            username: data.username || '',
            resetLink,
          });
          if (data.uid && data.accountType) {
            const col = data.accountType === 'advertiser' ? 'advertisers' : 'members';
            await db.collection(col).doc(String(data.uid)).set(
              {
                passwordResetStatus: 'Email sent via Gmail SMTP',
                lastPasswordResetAt: admin.firestore.FieldValue.serverTimestamp(),
              },
              { merge: true }
            );
          }
        } else if (data.type === 'contact_report') {
          await sendContactProblemEmail({
            username: data.username || '',
            registeredEmail: data.registeredEmail || '',
            message: data.message || '',
          });
        } else if (data.type === 'proof_of_payment') {
          let pdfBase64 = data.pdfBase64 || '';
          // Reassemble chunked PDF from proof_of_payments/{popId}
          if (!pdfBase64 && data.proofOfPaymentId) {
            const popDoc = await db
              .collection('proof_of_payments')
              .doc(data.proofOfPaymentId)
              .get();
            if (popDoc.exists) {
              const pop = popDoc.data();
              if (pop.inlinePdfBase64) {
                pdfBase64 = pop.inlinePdfBase64;
              } else if (pop.chunkCount > 0) {
                const chunksSnap = await popDoc.ref
                  .collection('chunks')
                  .orderBy('index')
                  .get();
                pdfBase64 = chunksSnap.docs.map((c) => c.data().data || '').join('');
              }
            }
          }
          await sendProofOfPaymentEmail({
            username: data.username || '',
            registeredEmail: data.registeredEmail || '',
            accountType: data.accountType || 'member',
            fileName: data.fileName || 'proof_of_payment.pdf',
            pdfBase64,
            note: data.note || '',
          });
        }
        await doc.ref.update({
          status: 'sent',
          sentAt: admin.firestore.FieldValue.serverTimestamp(),
        });
      } catch (err) {
        console.error(`Outbox item ${doc.id} failed:`, err.message);
        await doc.ref.update({
          status: 'error',
          lastError: err.message,
          updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        });
      }
    }
  } catch (err) {
    console.warn('Outbox poll error:', err.message);
  }
}

const PORT = Number(process.env.PORT || 8080);
app.listen(PORT, () => {
  console.log(`SA Listings Gmail SMTP mailer listening on port ${PORT}`);
  if (db) {
    setInterval(processOutbox, 30 * 1000);
    processOutbox();
  }
});
