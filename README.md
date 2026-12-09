# Akah Live (Flutter + LiveKit)

লাইভ স্ট্রিমিং ও চ্যাটের প্রথম সংস্করণ। হোস্ট ক্যামেরা/মাইক দিয়ে লাইভ করে, দর্শক রুমে ঢুকে দেখে ও চ্যাট করে।

## ১. LiveKit অ্যাকাউন্ট (ফ্রি টিয়ার আছে)
1. https://cloud.livekit.io এ প্রজেক্ট খুলুন।
2. Settings → Keys থেকে URL, API Key, API Secret নিন।

## ২. সার্ভার চালান
```bash
cd server
cp .env.example .env     # ভেতরে আপনার তিনটি মান বসান
npm install
npm start
```

## ৩. অ্যাপ চালান
Flutter SDK ইনস্টল থাকতে হবে (flutter.dev)।
```bash
# প্রজেক্ট ফোল্ডারে (যেখানে pubspec.yaml আছে)
flutter create --org com.akah --project-name akah_live --platforms android .
# লক্ষ্য করুন: এটি lib/main.dart ওভাররাইট করে না, তবে চাইলে আগে ব্যাকআপ রাখুন
flutter pub get
```
- `android_patch/AndroidManifest-additions.xml` অনুযায়ী ম্যানিফেস্টে পারমিশন যোগ করুন এবং `minSdk` 21 করুন।
- `lib/config.dart` এ সার্ভারের ঠিকানা দিন।
```bash
flutter run
```
লাইভ টেস্ট করতে দুইটি ডিভাইস লাগবে: একটিতে "লাইভ" চাপুন, অন্যটিতে রুম খুলে দেখুন।

## যা এখনও নেই (পরের ধাপ)
- লগইন (ফোন OTP/Google): এখন যে কেউ নাম দিয়ে ঢুকতে পারে
- কয়েন, উপহার ও পেমেন্ট (bKash/Nagad): এখন 🎁 শুধু একটি চ্যাট বার্তা
- রিপোর্ট, ব্লক, কনটেন্ট মডারেশন: লাইভ অ্যাপে Play Store এগুলো চায়
- ১-টু-১ ভিডিও কল, ফলো সিস্টেম
- সার্ভার ডেপ্লয় (Render/Railway/VPS) এবং https

## নিরাপত্তা
`.env` ফাইল কখনো Git-এ তুলবেন না। API Secret শুধু সার্ভারে থাকবে, অ্যাপে নয়।

## কম্পিউটারে Flutter ছাড়াই APK বানানো (GitHub Actions)
1. সার্ভার আগে অনলাইনে ডেপ্লয় করুন (Render/Railway ইত্যাদি) এবং একটি https ঠিকানা নিন।
2. এই পুরো ফোল্ডারটি একটি নতুন GitHub রিপোজিটরিতে আপলোড করুন (`server/.env` নয়, শুধু `.env.example`)।
3. রিপোজিটরির Settings → Secrets and variables → Actions → Variables-এ `SERVER_URL` নামে আপনার সার্ভারের ঠিকানা দিন।
4. Actions ট্যাবে "Build Akah Live APK" চালান। ৫–১০ মিনিট পর Artifacts থেকে `akah-live-apk` নামান, ভেতরে `app-release.apk` পাবেন।
5. APK ফোনে পাঠিয়ে ইনস্টল করুন (Install unknown apps অনুমতি দিতে হবে)।
এই APK ডিবাগ কী দিয়ে সাইন করা, তাই টেস্টের জন্য ঠিক আছে কিন্তু Play Store-এ দিতে নিজের release key লাগবে।
