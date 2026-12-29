CARA MENJALANKAN (Android)

1. Ekstrak zip, buka terminal di folder kamera_pintu.
2. flutter create . --project-name kamera_pintu --platforms android
3. flutter pub add firebase_core cloud_firestore flutter_vision flutter_litert camera audioplayers image
4. Isi folder assets/ (lihat assets/TARUH_FILE_DI_SINI.txt).
5. Firebase (sekali saja):
   npm install -g firebase-tools
   firebase login
   dart pub global activate flutterfire_cli
   flutterfire configure        (pilih project, platform android)
6. android/app/build.gradle.kts  ->  minSdk = 24
7. android/app/src/main/AndroidManifest.xml, di atas <application:
   <uses-permission android:name="android.permission.INTERNET"/>
   <uses-permission android:name="android.permission.CAMERA"/>
8. Firestore > Rules, tempel isi firestore.rules, lalu Publish.
9. flutter run

Catatan: kode belum pernah dijalankan atau diuji.
