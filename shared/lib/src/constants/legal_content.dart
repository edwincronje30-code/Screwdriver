/// Exact Terms & Conditions, POPIA Privacy Policy, and UI pop-up/checkbox text
/// from SA_Listings_Terms_and_Privacy_Policy-v3.txt.
abstract final class LegalContent {
  static const lastUpdated = 'December 29, 2026';

  static const ageGateTitle = 'WARNING: ADULTS ONLY (18+)';
  static const ageGateIntro =
      'SA Listings may contain sexually explicit material and adult social interactions intended strictly for individuals aged 18 years or older.';
  static const ageGateBullets = [
    'By entering, you confirm that you are at least 18 years old and that viewing adult content is legal in your area.',
    'All user interactions are strictly for voluntary social companionship. Prostitution, escorting, and paid sexual solicitation are strictly prohibited.',
    'You assume 100% legal and personal responsibility for your use of SA Listings.',
  ];
  static const ageGateAgreeButton = 'I AM 18 OR OLDER - I AGREE & ENTER';
  static const ageGateExitButton = 'I AM UNDER 18 - EXIT';

  static const registrationCheckboxText =
      'I confirm that I am at least 18 years old, I will not use SA Listings for prostitution or paid sexual solicitation, and I accept full responsibility for my actions under the Terms and Conditions and Privacy Policy.';

  static const prepaidEftCheckboxText =
      'I understand that this is a once-off, NON-REFUNDABLE prepaid EFT payment to SA Listings for 30 days of software access only. Access automatically stops after 30 days with no recurring charges. Payments do not guarantee dates or offline meetings.';

  static const termsTitle = 'TERMS AND CONDITIONS';
  static const termsIntro =
      'Please read these Terms and Conditions ("Terms") carefully before accessing, registering for, or making a payment on SA Listings (the "Service"), operated by SA Listings ("we," "us," or "our").\n\n'
      'By accessing the Service or completing an Electronic Funds Transfer (EFT) payment, you agree to be bound by these Terms. If you do not agree with any part of these Terms, you must immediately cease using the Service and refrain from making any payment.';

  static const List<LegalSection> termsSections = [
    LegalSection(
      title: '1. AGE RESTRICTION AND ELIGIBILITY (18+)',
      body:
          'The Service may display, host, or provide access to mature, explicit, or adult-oriented content ("Adult Content") and adult social interactions.\n'
          '- You affirm that you are at least 18 years of age (or the age of legal majority in your jurisdiction, whichever is higher).\n'
          '- You affirm that accessing Adult Content and participating in adult social networking is legal in your jurisdiction.\n'
          '- We strictly prohibit minors from accessing the Service. Any account suspected of belonging to an individual under 18 will be terminated immediately without refund.',
    ),
    LegalSection(
      title: '2. STRICTLY NO PROSTITUTION, SOLICITATION, OR ESCORTING',
      body:
          'SA Listings is strictly a digital social and entertainment platform. We do not encourage, facilitate, permit, or condone prostitution, escorting, human trafficking, or any form of paid sexual services.\n'
          '- Time and Companionship Only: To the extent any users choose to interact, communicate, or meet, any time spent together is strictly voluntary and solely for lawful social companionship. No money, gifts, or items of value may be offered, solicited, or exchanged for sexual acts or explicit physical services.\n'
          '- Zero Tolerance for Solicitation: You are strictly prohibited from using the Service to advertise, solicit, arrange, or negotiate prostitution, sexual favors in exchange for payment, or unlawful commercial sex work.\n'
          '- No Agency or Facilitation: SA Listings operates solely as a passive technology provider. We do not employ, vet, manage, screen, or represent any users, nor do we take any commission or fee related to offline meetings or personal arrangements between users.',
    ),
    LegalSection(
      title: '3. PREPAID EFT PAYMENTS, 30-DAY ACCESS, AND NO REFUNDS',
      body:
          'Access to paid features on the Service operates strictly on a once-off, prepaid basis via Electronic Funds Transfer (EFT).\n'
          '- Platform Access Fee Only: Any EFT payment made to SA Listings is strictly a software access fee for using the digital features of the Service. Payments are not for, and do not guarantee, dates, companionship, meetings, or interactions with any user.\n'
          '- 30-Day Validity Period: Upon confirmation and clearance of your EFT payment in our bank account, your account access will be activated for a fixed period of thirty (30) calendar days ("Access Period").\n'
          '- Automatic Expiration (No Recurring Billing): There are no recurring charges, automatic renewals, or debit orders. Once the 30-day Access Period expires, your paid access will automatically stop. To continue using paid features, you must manually initiate a new prepaid EFT payment.\n'
          '- Payment Reference & Activation Delays: You are solely responsible for using the exact payment reference provided during checkout. We are not liable for activation delays caused by incorrect references, inter-bank clearing times, or payments made over weekends and public holidays.\n'
          '- Strict No-Refund Policy: Because digital access is granted immediately upon payment clearance, all EFT payments are final and non-refundable to the fullest extent permitted by law. No partial or full refunds will be issued for unused days, dissatisfaction with user interactions, or account termination resulting from a breach of these Terms.',
      linkLabel: 'Payments Department Link',
      linkEmail: 'salistings123payments@gmail.com',
    ),
    LegalSection(
      title: '4. NATURE OF CONTENT & ASSUMPTION OF RISK',
      body:
          'You acknowledge and understand that:\n'
          '- The Service may contain or display sexually explicit material, nudity, or mature themes intended strictly for consenting adults.\n'
          '- You are accessing the Service and interacting with other users voluntarily and at your own sole discretion and risk.\n'
          '- Offline Meetings: We do not conduct criminal background checks or identity verifications on users. If you choose to communicate with or meet another user offline, you do so entirely at your own risk and are solely responsible for your personal safety and compliance with the law.',
    ),
    LegalSection(
      title: '5. USER RESPONSIBILITY AND PROHIBITED CONDUCT',
      body:
          'All responsibility for the use of the Service lies exclusively with you, the user. By using the Service, you agree that you are solely responsible for:\n'
          '- All profile information, messages, images, videos, or other content you upload, post, view, or share ("User Content").\n'
          '- Ensuring that your online and offline conduct complies with all applicable laws of the Republic of South Africa and your local jurisdiction.\n'
          '- Strictly Prohibited Activities: You agree NOT to use the Service to:\n'
          '  * Engage in or promote prostitution, escorting, pimping, or human trafficking.\n'
          '  * Upload, create, view, or distribute Child Sexual Abuse Material (CSAM) or exploit minors in any way.\n'
          '  * Share non-consensual sexual content (revenge porn, deepfakes, or private media shared without explicit consent).\n'
          '  * Harass, extort, blackmail, defraud, or threaten any user.',
    ),
    LegalSection(
      title: '6. DISCLAIMER OF WARRANTIES ("AS-IS" BASIS)',
      body:
          'The Service is provided on an "AS IS" and "AS AVAILABLE" basis without warranties of any kind, whether express or implied. We do not warrant that:\n'
          '- The Service will be uninterrupted, secure, or error-free.\n'
          '- Any User Content or user representations are accurate, truthful, or lawful.\n'
          '- You will achieve any specific social outcome or response from other users during your 30-day Access Period.',
    ),
    LegalSection(
      title: '7. LIMITATION OF LIABILITY',
      body:
          'To the fullest extent permitted by South African law, SA Listings, its owners, developers, employees, and affiliates shall not be liable for any direct, indirect, incidental, special, consequential, or punitive damages resulting from:\n'
          '- Your access to, use of, or inability to use the Service.\n'
          '- Your exposure to Adult Content or User Content on the Service.\n'
          '- The conduct, communications, or offline actions of any user of the Service.\n'
          '- Any legal, criminal, financial, or personal consequences arising from your violation of these Terms or applicable laws.',
    ),
    LegalSection(
      title: '8. INDEMNIFICATION',
      body:
          'You agree to defend, indemnify, and hold harmless SA Listings and its affiliates from and against any and all claims, damages, obligations, losses, liabilities, costs, or debt, and expenses (including legal and attorney\'s fees) arising from:\n'
          '- Your use of and access to the Service.\n'
          '- Your violation of any provision of these Terms (including Section 2 regarding prostitution and solicitation).\n'
          '- Your interactions or offline meetings with any other user.\n'
          '- Your violation of any third-party right or applicable law.',
    ),
    LegalSection(
      title: '9. CONTENT MODERATION AND ACCOUNT TERMINATION',
      body:
          'While we are not obligated to monitor all User Content, we reserve the right—at our sole discretion—to remove any content, investigate suspected violations, cooperate with the South African Police Service (SAPS) or other law enforcement authorities, and immediately terminate or ban any user account without prior notice or refund if we suspect a breach of these Terms or illegal activity.',
      linkLabel: 'Report a Problem Link',
      linkEmail: 'salistings123problems@gmail.com',
    ),
    LegalSection(
      title: '10. GOVERNING LAW',
      body:
          'These Terms shall be governed and construed in accordance with the laws of the Republic of South Africa, without regard to its conflict of law provisions.',
    ),
    LegalSection(
      title: '11. SEVERABILITY AND CHANGES TO TERMS',
      body:
          'If any provision of these Terms is held to be invalid or unenforceable by a court, the remaining provisions will remain in full force and effect. We reserve the right to modify these Terms at any time. Continued use of the Service after updates constitutes acceptance of the revised Terms.',
    ),
  ];

  static const privacyTitle = 'PRIVACY POLICY (POPIA COMPLIANT - SOUTH AFRICA)';
  static const privacyIntro =
      'SA Listings ("we," "us," or "our") respects your privacy and is committed to protecting your personal information in accordance with the Protection of Personal Information Act, 4 of 2013 ("POPIA") of the Republic of South Africa.';

  static const List<LegalSection> privacySections = [
    LegalSection(
      title: '1. INFORMATION WE COLLECT',
      body:
          'When you register for or use SA Listings, we may collect:\n'
          '- Account Information: Username, email address, password (encrypted), and age confirmation status.\n'
          '- Profile & User Content: Photos, bio text, preferences, and messages you voluntarily upload or send on the Service.\n'
          '- Payment & Transaction Data: EFT payment references, proof of payment notifications, and transaction dates (we do not store your online banking login credentials).\n'
          '- Technical & Security Logs: IP addresses, device type, browser information, and timestamps of consent to prevent fraud, verify age compliance, and protect platform security.',
    ),
    LegalSection(
      title: '2. HOW WE USE YOUR INFORMATION',
      body:
          'We process your personal information strictly to:\n'
          '- Create, manage, and authenticate your user account.\n'
          '- Verify EFT payments and activate your 30-day prepaid access period.\n'
          '- Enforce our Terms and Conditions, prevent fraud, and block illegal activities (including underage access or solicitation).\n'
          '- Respond to customer support inquiries and comply with legal obligations.',
    ),
    LegalSection(
      title: '3. SHARING AND DISCLOSURE OF INFORMATION',
      body:
          'We do NOT sell, rent, or trade your personal information to third parties. We may only disclose information:\n'
          '- To technical service providers (such as web hosting or email providers) bound by strict confidentiality obligations.\n'
          '- To the South African Police Service (SAPS), courts, or regulatory authorities when legally required by subpoena, court order, or to report suspected illegal acts such as CSAM, human trafficking, or fraud.',
    ),
    LegalSection(
      title: '4. DATA SECURITY AND RETENTION',
      body:
          'We implement reasonable technical and organizational security measures (such as HTTPS encryption and password hashing) to protect your data against unauthorized access or loss. We retain account and transaction records only as long as necessary to operate the Service, resolve disputes, and comply with South African tax and legal record-keeping laws.',
    ),
    LegalSection(
      title: '5. YOUR RIGHTS UNDER POPIA',
      body:
          'As a user in South Africa, you have the right to:\n'
          '- Request access to the personal information we hold about you.\n'
          '- Request the correction or deletion of your personal information (subject to legal retention requirements).\n'
          '- Object to the processing of your personal information or withdraw consent by deleting your account and ceasing use of the Service.\n'
          '- Lodge a complaint with the Information Regulator (South Africa) if you believe your data rights have been infringed.',
    ),
    LegalSection(
      title: '6. CONTACT INFORMATION',
      body:
          'For privacy requests, account deletion, general assistance, or legal inquiries, please reach out to our team using the clickable links below:',
      links: [
        LegalLink(
          label: 'Contact Customer Support',
          email: 'salistings123support@gmail.com',
        ),
        LegalLink(
          label: 'Contact Payments Department',
          email: 'salistings123payments@gmail.com',
        ),
        LegalLink(
          label: 'Report a Problem',
          email: 'salistings123problems@gmail.com',
        ),
      ],
    ),
  ];
}

class LegalSection {
  const LegalSection({
    required this.title,
    required this.body,
    this.linkLabel,
    this.linkEmail,
    this.links = const [],
  });

  final String title;
  final String body;
  final String? linkLabel;
  final String? linkEmail;
  final List<LegalLink> links;
}

class LegalLink {
  const LegalLink({required this.label, required this.email});

  final String label;
  final String email;
}
