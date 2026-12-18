import FBSDKCoreKit
import Flutter

/// Applies Facebook App ID and Client Token before [ApplicationDelegate.initializeSDK].
enum FacebookCredentials {
  private static var applied = false

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "cognitive_simulator/facebook_credentials",
      binaryMessenger: registrar.messenger()
    )
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "setCredentials":
        guard let args = call.arguments as? [String: Any],
              let appId = args["appId"] as? String,
              let clientToken = args["clientToken"] as? String
        else {
          result(
            FlutterError(
              code: "invalid_arguments",
              message: "appId and clientToken are required strings",
              details: nil
            )
          )
          return
        }
        do {
          try apply(appId: appId, clientToken: clientToken)
          result(nil)
        } catch let error as CredentialsError {
          result(
            FlutterError(
              code: error.code,
              message: error.message,
              details: nil
            )
          )
        } catch {
          result(
            FlutterError(
              code: "credentials_failed",
              message: error.localizedDescription,
              details: nil
            )
          )
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private struct CredentialsError: Error {
    let code: String
    let message: String
  }

  private static func apply(appId: String, clientToken: String) throws {
    let id = appId.trimmingCharacters(in: .whitespacesAndNewlines)
    let token = clientToken.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !id.isEmpty, !token.isEmpty else {
      throw CredentialsError(
        code: "invalid_arguments",
        message: "appId and clientToken must be non-empty"
      )
    }

    if applied {
      throw CredentialsError(
        code: "already_configured",
        message: "Facebook credentials were already applied this session"
      )
    }

    Settings.shared.appID = id
    Settings.shared.clientToken = token
    applied = true
  }
}