# Product

<!-- impeccable:product-schema 1 -->

## Platform

web

## Users

Prospective Sevak Library members in India, applying for a new library membership. Most arrive from WhatsApp or SMS payment links on an Android phone, often on slow mobile data, and are not highly technical. A smaller secondary audience is existing members checking an application or membership status from the same links.

## Product Purpose

A public membership admission form for Sevak Library (Being Sevak Charitable Trust). It collects the applicant's details and documents, records the admission fee payment, and lets the applicant track the application until the library issues a Membership ID. Success means a complete, correct submission on the first try and a payment the library can verify without a support call.

## Positioning

A phone-first, low-friction admission flow tied directly to the library's existing manual UPI QR and UTR verification, so the library can accept members without a payment aggregator or a Play Store app.

## Operating Context

- Applicants share a reference (e.g. `SL-20260807-B7D858`) and follow a `#/pay/{ref}` link to finish payment.
- Payment is made by scanning the library's UPI QR (`payment-qr.png`) and entering the transaction / UTR ID afterwards; the library verifies it in the CRM.
- The form may be opened inside an in-app browser on a phone; there is no login for applicants.
- Library staff use a separate CRM admin panel to review applications and payments.

## Capabilities and Constraints

- Existing React + Vite single-page app; hash routing (`#/`, `#/pay/:ref`, `#/renew/:ref`).
- Talks to the CRM API at `crm.acticosinfotech.com` (absolute base in production).
- Payment screen is manual: static UPI QR, amount, and a transaction / UTR input. No payment gateway, no automatic verification.
- Photos (passport, identity, drawn signature) are uploaded with the application; the client compresses them before upload.
- Membership plans and fees come from the CRM (`/plans`) with bundled fallbacks.
- Must work on a modest Android phone with an unstable connection; avoid heavy assets and heavy interactions.

## Brand Commitments

- Name: **Sevak Library**; initiative of **Being Sevak Charitable Trust**.
- Existing green identity (deep green / warm off-white) and the Sevak Library logo must be preserved.
- Line in use: "Turning Pages, Changing Lives." The Vidhya Project is the charitable purpose referenced on the form.
- Copy is factual; no invented testimonials, statistics, or endorsements.

## Evidence on Hand

- `public/sevak-logo.png` and `public/logo.svg` — real logo assets.
- `public/payment-qr.png` — the library's real UPI payment QR.
- Real form copy and field labels in `src/formConfig.js`.
- Existing applicant flow: submit → pay → track, documented by the app's own states.

## Product Principles

1. One clear next action per screen; never make a phone user guess.
2. Trust over decoration: a library membership is a formal, paid commitment.
3. Every error says what went wrong and what to do next, in plain language.
4. Fast on a weak connection, usable with one thumb.
5. Preserve real facts and real documents; never fabricate proof.

## Accessibility & Inclusion

- Mobile-first, minimum 44px touch targets and 16px inputs to avoid iOS zoom.
- Sufficient contrast for outdoor phone use; no colour-only status.
- Clear focus states and labels for every input; errors announced next to the field.
- Form must remain usable at 200% text zoom and on small (360px) screens.
