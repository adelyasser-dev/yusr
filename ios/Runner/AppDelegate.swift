import Flutter
import UIKit
import UserNotifications
import AVFoundation

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)

    // الإشعارات: عشان تظهر والتطبيق مفتوح، ولما المستخدم يدوس عليها.
    if #available(iOS 10.0, *) {
      UNUserNotificationCenter.current().delegate = self
    }

    // الصوت في الخلفية: جلسة تشغيل بتخلّي التلاوة تكمل لو الشاشة اتقفلت.
    do {
      try AVAudioSession.sharedInstance().setCategory(.playback,
                                                     mode: .spokenAudio,
                                                     options: [.duckOthers])
    } catch {
      // مش مشكلة تمنع الإقلاع — الصوت هيشتغل في المقدمة عادي.
    }

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
