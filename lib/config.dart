// সার্ভারের ঠিকানা। বিল্ড করার সময় দেওয়া যায়:
//   flutter build apk --dart-define=SERVER_URL=https://your-server.example.com
// না দিলে নিচের ডিফল্ট ব্যবহার হবে (Android emulator থেকে নিজের কম্পিউটারের সার্ভার)।
const String kServerUrl =
    String.fromEnvironment('SERVER_URL', defaultValue: 'http://10.0.2.2:3000');
