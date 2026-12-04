import Flutter
import UIKit
import Vision

@main
@objc class AppDelegate: FlutterAppDelegate {
  private let detectorQueue = DispatchQueue(label: "com.scanpro.document-detector", qos: .userInitiated)

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    let controller = window?.rootViewController as! FlutterViewController
    let channel = FlutterMethodChannel(
      name: "scanpro/document_detector",
      binaryMessenger: controller.binaryMessenger
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "detect", let self else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard
        let arguments = call.arguments as? [String: Any],
        let data = arguments["bytes"] as? FlutterStandardTypedData,
        let width = arguments["width"] as? Int,
        let height = arguments["height"] as? Int
      else {
        result(nil)
        return
      }
      let format = arguments["sourceFormat"] as? String ?? "bgra"
      self.detectorQueue.async {
        let detection = self.detect(
          bytes: data.data,
          width: width,
          height: height,
          format: format
        )
        DispatchQueue.main.async { result(detection) }
      }
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  private func detect(
    bytes: Data,
    width: Int,
    height: Int,
    format: String
  ) -> [String: Any]? {
    guard let cgImage = makeCGImage(bytes: bytes, width: width, height: height, format: format) else {
      return nil
    }
    let request = VNDetectRectanglesRequest()
    request.maximumObservations = 1
    request.minimumConfidence = 0.45
    request.minimumAspectRatio = 0.2
    request.maximumAspectRatio = 1.0
    request.minimumSize = 0.12
    request.quadratureTolerance = 28
    let handler = VNImageRequestHandler(cgImage: cgImage, orientation: .up)
    do {
      try handler.perform([request])
    } catch {
      return nil
    }
    guard let observation = request.results?.first else { return nil }
    let box = observation.boundingBox
    let topLeft = CGPoint(
      x: observation.topLeft.x * CGFloat(width),
      y: (1 - observation.topLeft.y) * CGFloat(height)
    )
    let topRight = CGPoint(
      x: observation.topRight.x * CGFloat(width),
      y: (1 - observation.topRight.y) * CGFloat(height)
    )
    let bottomRight = CGPoint(
      x: observation.bottomRight.x * CGFloat(width),
      y: (1 - observation.bottomRight.y) * CGFloat(height)
    )
    let bottomLeft = CGPoint(
      x: observation.bottomLeft.x * CGFloat(width),
      y: (1 - observation.bottomLeft.y) * CGFloat(height)
    )
    let topWidth = hypot(topRight.x - topLeft.x, topRight.y - topLeft.y)
    let bottomWidth = hypot(bottomRight.x - bottomLeft.x, bottomRight.y - bottomLeft.y)
    let leftHeight = hypot(bottomLeft.x - topLeft.x, bottomLeft.y - topLeft.y)
    let rightHeight = hypot(bottomRight.x - topRight.x, bottomRight.y - topRight.y)
    let aspect = (topWidth + bottomWidth) / max(CGFloat(1), leftHeight + rightHeight)
    let pageType: String
    if aspect > 1.45 {
      pageType = "book"
    } else if aspect < 0.72 {
      pageType = "receipt"
    } else {
      pageType = "document"
    }
    let areaRatio = box.width * box.height
    let hint: String
    if areaRatio < 0.25 {
      hint = "moveCloser"
    } else if observation.confidence < 0.68 {
      hint = "holdSteady"
    } else {
      hint = "none"
    }
    return [
      "quad": [
        "topLeft": point(topLeft),
        "topRight": point(topRight),
        "bottomRight": point(bottomRight),
        "bottomLeft": point(bottomLeft),
      ],
      "confidence": Double(observation.confidence),
      "pageType": pageType,
      "hint": hint,
    ]
  }

  private func makeCGImage(
    bytes: Data,
    width: Int,
    height: Int,
    format: String
  ) -> CGImage? {
    if format == "jpeg", let image = UIImage(data: bytes), let cgImage = image.cgImage {
      return cgImage
    }
    guard format == "bgra" else { return nil }
    guard let provider = CGDataProvider(data: bytes as CFData),
          let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
          let image = CGImage(
            width: width,
            height: height,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue)
              .union(.byteOrder32Little),
            provider: provider,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
          ) else {
      return nil
    }
    return image
  }

  private func point(_ value: CGPoint) -> [String: Double] {
    ["x": Double(value.x), "y": Double(value.y)]
  }
}
