# مفاتيح التوقيع (Release signing)

الريبو ده **مفيهوش** الـ keystore ولا الباسوردات، عن قصد. عشان تبني نسخة تتركب
فوق النسخة اللي عند المستخدمين، لازم تستخدم نفس مفتاح التوقيع.

## اللي محتاج تعمله مرة واحدة

1. حطّ ملف الـ keystore هنا:
   `android/keystore/yusr-release.jks`
2. اعمل ملف `android/key.properties` (جنب `build.gradle`) واملأه:

   ```
   storePassword=<باسورد الـ keystore>
   keyPassword=<باسورد المفتاح>
   keyAlias=<اسم المفتاح>
   storeFile=keystore/yusr-release.jks
   ```

   `android/key.properties.example` فيه نفس الشكل بقيم وهمية.

3. `flutter build apk --release --target-platform android-arm64`

## مهم

- بصمة الشهادة (SHA-256) لازم تفضل `db416f76…85f3`. أي مفتاح تاني معناه إن
  المستخدم لازم يمسح التطبيق ويركبه من جديد، وده بيمسح حالته كلها.
- من غير `key.properties` البيلد بيفشل برسالة واضحة (`android/app/build.gradle`
  بيقرأ الملف)، فمفيش خطر إن حد يبني نسخة موقّعة بمفتاح تصحيح بالغلط.
- ملفات `*.jks` و`key.properties` مستثناة من أي أرشيف سورس بنبعته.
