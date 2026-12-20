import PDFKit
import UserNotifications
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    GeneratedPluginRegistrant.register(with: self)
    if let messenger = registrar(forPlugin: "TideDocuments")?.messenger() {
      let channel = FlutterMethodChannel(name:"com.xiaomanbump.xiaoman_bump/updater",binaryMessenger: messenger)
      channel.setMethodCallHandler { call,result in
        guard call.method == "pdfPage", let args = call.arguments as? [String:Any],
              let file = args["path"] as? String, let i = args["index"] as? Int else {
          result(FlutterMethodNotImplemented); return
        }
        DispatchQueue.global(qos:.userInitiated).async {
          guard let doc = PDFDocument(url: URL(fileURLWithPath:file)), !doc.isLocked else {
            DispatchQueue.main.async { result(FlutterError(code:"PDF",message:"无法读取",details:nil)) };return
          }
          if i < 0 { let count = doc.pageCount;DispatchQueue.main.async {result(count)};return }
          guard let page = doc.page(at:i) else {DispatchQueue.main.async {result(nil)};return}
          let data = page.thumbnail(of:CGSize(width:1200,height:1600),for:.mediaBox).jpegData(compressionQuality:0.94)
          DispatchQueue.main.async {result(data.map { FlutterStandardTypedData(bytes:$0) })}
        }
      }
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
