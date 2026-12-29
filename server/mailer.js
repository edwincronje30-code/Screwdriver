'use strict';

const nodemailer = require('nodemailer');

const PROBLEMS_EMAIL =
  process.env.PROBLEMS_EMAIL || 'salistings123problems@gmail.com';
const PAYMENTS_EMAIL =
  process.env.PAYMENTS_EMAIL || 'salistings123payments@gmail.com';

let cachedTransporter = null;

function getTransporter() {
  if (cachedTransporter) return cachedTransporter;

  const user = process.env.GMAIL_USER;
  const pass = process.env.GMAIL_APP_PASSWORD;
  if (!user || !pass) {
    throw new Error(
      'Missing GMAIL_USER or GMAIL_APP_PASSWORD environment variables.'
    );
  }

  const host = process.env.SMTP_HOST || 'smtp.gmail.com';
  const port = Number(process.env.SMTP_PORT || 465);
  const secure =
    process.env.SMTP_SECURE !== undefined
      ? process.env.SMTP_SECURE === 'true'
      : port === 465;

  cachedTransporter = nodemailer.createTransport({
    host,
    port,
    secure, // true for 465 SSL, false for 587 STARTTLS
    auth: {
      user,
      pass,
    },
    ...(port === 587 ? { requireTLS: true } : {}),
  });

  return cachedTransporter;
}

function fromHeader() {
  return `"SA Listings" <${process.env.GMAIL_USER}>`;
}

async function sendPasswordResetEmail({ toEmail, username, resetLink }) {
  const transporter = getTransporter();
  const greeting = username ? `Hello @${username},` : 'Hello,';
  const linkBlock = resetLink
    ? `\nClick the link below to set a new password:\n${resetLink}\n`
    : `\nPlease open the SA Listings app and follow the password reset email link sent by Firebase Auth.\n`;

  const info = await transporter.sendMail({
    from: fromHeader(),
    to: toEmail,
    subject: 'SA Listings — Password Reset Instructions',
    text:
      `${greeting}\n\n` +
      `We received a password reset request for your SA Listings account (${toEmail}).\n` +
      linkBlock +
      `\nIf you did not request this reset, you can safely ignore this email.\n\n` +
      `— SA Listings`,
  });

  return { messageId: info.messageId };
}

async function sendContactProblemEmail({ username, registeredEmail, message }) {
  const transporter = getTransporter();
  const info = await transporter.sendMail({
    from: fromHeader(),
    to: PROBLEMS_EMAIL,
    replyTo: registeredEmail || undefined,
    subject: `[SA Listings Problem Report] @${username || 'unknown'}`,
    text:
      `Username: @${username || 'unknown'}\n` +
      `Registered Email: ${registeredEmail || 'Not found'}\n` +
      `Submitted At: ${new Date().toISOString()}\n\n` +
      `Problem Description:\n` +
      `----------------------------------------\n` +
      `${message}\n` +
      `----------------------------------------\n`,
  });

  return { messageId: info.messageId };
}

async function sendProofOfPaymentEmail({
  username,
  registeredEmail,
  accountType,
  fileName,
  pdfBase64,
  note,
}) {
  const transporter = getTransporter();
  const safeName =
    fileName && fileName.toLowerCase().endsWith('.pdf')
      ? fileName
      : `${fileName || 'proof_of_payment'}.pdf`;

  const pdfBuffer = Buffer.from(pdfBase64, 'base64');
  if (pdfBuffer.length < 5 || pdfBuffer.subarray(0, 4).toString() !== '%PDF') {
    throw new Error('Attachment is not a valid PDF file.');
  }

  const info = await transporter.sendMail({
    from: fromHeader(),
    to: PAYMENTS_EMAIL,
    replyTo: registeredEmail || undefined,
    subject: `[SA Listings Proof of Payment] @${username || 'unknown'} (${accountType || 'member'})`,
    text:
      `A new PDF Proof of Payment has been uploaded.\n\n` +
      `Username: @${username || 'unknown'}\n` +
      `Account Type: ${accountType || 'member'}\n` +
      `Registered Email: ${registeredEmail || 'N/A'}\n` +
      `File: ${safeName} (${pdfBuffer.length} bytes)\n` +
      `Uploaded At: ${new Date().toISOString()}\n` +
      (note ? `Note: ${note}\n` : '') +
      `\nPlease verify payment and activate Paid Membership in the Admin app within 24 hours.\n`,
    attachments: [
      {
        filename: safeName,
        content: pdfBuffer,
        contentType: 'application/pdf',
      },
    ],
  });

  return { messageId: info.messageId };
}

module.exports = {
  getTransporter,
  sendPasswordResetEmail,
  sendContactProblemEmail,
  sendProofOfPaymentEmail,
  PROBLEMS_EMAIL,
  PAYMENTS_EMAIL,
};
