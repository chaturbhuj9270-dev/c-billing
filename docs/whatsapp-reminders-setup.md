# WhatsApp reminders: setup

These steps start the automatic pending-amount reminders. Until step 6 is done, the app shows "WhatsApp reminders are not started yet" and nothing can be sent.

**Never put the access token or app secret in chat, in email or in this repository.**

## 1. Meta account
1. Create a Meta Business account and verify the business.
2. In Meta for Developers, create an app of type Business and add **WhatsApp**.
3. Add a phone number for C-Billing. Best is a number that is not used in WhatsApp now.
4. Add a payment method. Billing should be in ₹.

## 2. Message text
Create one template in WhatsApp Manager and add it in three languages.

- Name: `pending_reminder`
- Category: **Utility**
- Languages: English (`en`), Hindi (`hi`), Marathi (`mr`)
- Body only: no header, footer or buttons

English:

> Hello {{1}}, this is a payment reminder from {{2}}. Your pending amount is ₹{{3}} as on {{4}}. If you have already paid, please ignore this message. For questions, call {{5}}. Reply STOP to stop these reminders.

Hindi:

> नमस्ते {{1}}, यह {{2}} की ओर से भुगतान का रिमाइंडर है। आपकी बकाया राशि ₹{{3}} है ({{4}} तक)। अगर आपने भुगतान कर दिया है, तो कृपया इस मैसेज को अनदेखा करें। सवाल हो तो {{5}} पर कॉल करें। ये रिमाइंडर बंद करने के लिए STOP लिखकर भेजें।

Marathi:

> नमस्कार {{1}}, हे {{2}} कडून पेमेंटचे रिमाइंडर आहे. तुमची बाकी रक्कम ₹{{3}} आहे ({{4}} पर्यंत). तुम्ही पेमेंट केले असल्यास कृपया या मेसेजकडे दुर्लक्ष करा. काही प्रश्न असल्यास {{5}} वर कॉल करा. हे रिमाइंडर बंद करण्यासाठी STOP लिहून पाठवा.

Sample values for the review: `{{1}}` Asha Patil, `{{2}}` Shree Store, `{{3}}` 2,500, `{{4}}` 05 Jan 2027, `{{5}}` 9000000001.

If a text is changed here, change `waMessagePreview` in the app too. The number and order of the five values must stay the same.

## 3. Secrets
In Meta Business settings, create a **system user** token without an end date, with the permission `whatsapp_business_messaging`. Then run these commands in the project folder. Each one asks for the value.

```
firebase functions:secrets:set WHATSAPP_ACCESS_TOKEN
firebase functions:secrets:set WHATSAPP_APP_SECRET
firebase functions:secrets:set WHATSAPP_VERIFY_TOKEN
```

- `WHATSAPP_APP_SECRET`: Meta app > App settings > Basic.
- `WHATSAPP_VERIFY_TOKEN`: a long random word that you choose. It is needed again in step 5.

All three must exist before the next publish of the server functions. Without them that publish fails, also for changes that have nothing to do with WhatsApp.

## 4. Publish the server functions

```
cd functions && npm test && cd ..
firebase deploy --only functions
```

The result shows the address of `whatsappWebhook`.

## 5. Webhook
In the Meta app, open WhatsApp > Configuration:

1. Callback URL: the address of `whatsappWebhook`. Verify token: the word from step 3.
2. Subscribe to the fields `messages` and `template_category_update`.

Without this, the app does not know what was delivered, and STOP replies are not seen. Do not start sending before it works.

## 6. Switch on
In the Firestore console, create the document `app_config/whatsapp`:

| Field | Type | Value |
|---|---|---|
| `enabled` | boolean | `true` |
| `phoneNumberId` | string | Phone number ID from Meta > WhatsApp > API setup (not the phone number) |
| `monthlyLimit` | number | Messages per shop per month. 500 if left out |
| `dailyLimit` | number | Messages per day for all shops together. 250 if left out; raise it only when Meta raises the limit |
| `apiVersion` | string | Meta API version. `v24.0` if left out; compare with the version on Meta's API setup page |

Set `enabled` to `false` to stop all sending at once.

## 7. First test
Make a customer with your own mobile number and a small pending amount. Send one reminder, check the text and the amount, then reply STOP and check that a second reminder is refused. After that, start with one shop.

A reply of STOP blocks the number for all shops. To use the number again, delete its document in `whatsapp_blocked`.

## If sending stops by itself
When Meta moves the text to the "marketing" category, each message costs about 7 times more. Sending then stops and `pausedReason` is `marketing`. Ask Meta to review the category, or accept the price: set `allowMarketing` to `true`, delete `pausedReason` and set `enabled` to `true`.
