import FirebaseCore
import FirebaseMessaging
import Flutter
import UIKit
import UserNotifications
import WidgetKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  /// `true` depois que o UIKit avisou `didFinishLaunching`: plugin registrado
  /// depois disso perdeu o aviso (ver `replayMissedMessagingLaunchSetup`).
  private var didPostFinishLaunching = false
  private var launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  /// Plugins já registrados: daqui em diante o toque segue o caminho normal.
  private var isEngineReady = false
  /// Toque no push FCM que abriu o app, entregue antes do engine existir: a
  /// resposta do iOS e o retorno dela, para repassar o toque inteiro ao plugin.
  private var pendingLaunchPushTap: PendingNotificationTap?
  /// Plugin do firebase_messaging, guardado no registro dos plugins.
  private var messagingPlugin: NSObject?
  /// Quando o app terminou o launch e se ficou ativo desde então: separa o
  /// toque que abriu o app do toque com o app em segundo plano.
  private var launchedAt = Date()
  private var hasBecomeActive = false
  /// Toque até esse tempo depois do launch ainda é o que abriu o app.
  private static let launchTapWindow: TimeInterval = 2

  // App fechado: o iOS entrega o toque logo após o launch, antes de o engine
  // implícito registrar os plugins — o repasse do FlutterAppDelegate não acha
  // ninguém e o destino se perdia. Com UIScene o push também não vem nas
  // `launchOptions`. Guarda o toque e, com o engine pronto, entrega ao
  // firebase_messaging como notificação inicial E repassa o toque (ver
  // `replayMissedMessagingLaunchSetup`); o Dart lê em `getInitialMessage`.
  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    let userInfo = response.notification.request.content.userInfo
    if let messageId = userInfo["gcm.message_id"] {
      if !isEngineReady {
        NSLog("[nexaGO push] toque %@ antes do engine: guardado", "\(messageId)")
        pendingLaunchPushTap = PendingNotificationTap(
          center: center, response: response, completionHandler: completionHandler)
        return
      }
      if isLaunchPhase {
        // Engine pronto, mas o Dart ainda não escuta `onMessageOpenedApp`: o
        // aviso do plugin se perdia. Marca como a notificação que abriu o app
        // para o Dart buscar em `getInitialMessage`, sem depender do horário.
        let marked = markAsLaunchNotification(userInfo)
        NSLog(
          "[nexaGO push] toque %@ no launch: inicial=%@", "\(messageId)",
          marked ? "sim" : "nao")
      } else {
        NSLog("[nexaGO push] toque %@ com app em segundo plano", "\(messageId)")
      }
    }
    super.userNotificationCenter(
      center, didReceive: response, withCompletionHandler: completionHandler)
  }

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Inicializa Firebase nativo antes do engine (FCM/APNs). O Dart também chama
    // Firebase.initializeApp; se o default app já existir, o plugin reutiliza.
    FirebaseApp.configure()

    // Toque em push: o iOS entrega a resposta ao delegate do
    // UNUserNotificationCenter, que estava nil — o toque abria o app e não
    // chegava ao Dart (nem `onMessageOpenedApp`, nem a rota). O FlutterAppDelegate
    // repassa aos plugins que se registram como application delegate
    // (firebase_messaging e flutter_local_notifications). Tem de ser antes do
    // fim do launch para o iOS entregar o toque que abriu o app.
    UNUserNotificationCenter.current().delegate = self
    self.launchOptions = launchOptions
    launchedAt = Date()
    NotificationCenter.default.addObserver(
      forName: UIApplication.didFinishLaunchingNotification,
      object: nil,
      queue: nil
    ) { [weak self] _ in
      self?.didPostFinishLaunching = true
    }

    let result = super.application(application, didFinishLaunchingWithOptions: launchOptions)

    // Com FlutterImplicitEngineDelegate os plugins registram depois do didFinishLaunching.
    // O firebase_messaging escuta UIApplicationDidFinishLaunchingNotification no init do
    // plugin — tarde demais — e nunca chama registerForRemoteNotifications.
    application.registerForRemoteNotifications()

    // O iOS guarda o último número de badge até o próprio app trocar, e o app
    // nunca trocava: um push com `badge` deixava o ícone com o mesmo número pra
    // sempre. `didBecomeActiveNotification` sai também com UIScene, onde o
    // `applicationDidBecomeActive` do delegate não é chamado.
    NotificationCenter.default.addObserver(
      forName: UIApplication.didBecomeActiveNotification,
      object: nil,
      queue: .main
    ) { [weak self] _ in
      self?.hasBecomeActive = true
      AppDelegate.clearIconBadge()
    }

    return result
  }

  private var isLaunchPhase: Bool {
    !hasBecomeActive || Date().timeIntervalSince(launchedAt) < Self.launchTapWindow
  }

  /// Grava no plugin a notificação que abriu o app, como ele faria se ela
  /// viesse nas `launchOptions` (com UIScene não vem). Na sequência o toque
  /// repassado marca o mesmo id como aberto: o plugin não dispara
  /// `onMessageOpenedApp` e o `getInitialMessage` devolve a notificação.
  private func markAsLaunchNotification(_ userInfo: [AnyHashable: Any]) -> Bool {
    guard let plugin = messagingPlugin,
      let pluginClass: AnyObject = NSClassFromString("FLTFirebaseMessagingPlugin")
    else { return false }
    let toDict = NSSelectorFromString("remoteMessageUserInfoToDict:")
    guard pluginClass.responds(to: toDict),
      let dict = pluginClass.perform(toDict, with: userInfo)?.takeUnretainedValue()
    else { return false }
    plugin.setValue(dict, forKey: "initialNotification")
    plugin.setValue(userInfo["gcm.message_id"], forKey: "initialNotificationID")
    return true
  }

  private static func clearIconBadge() {
    if #available(iOS 16.0, *) {
      UNUserNotificationCenter.current().setBadgeCount(0, withCompletionHandler: nil)
    } else {
      UIApplication.shared.applicationIconBadgeNumber = 0
    }
  }

  override func application(
    _ application: UIApplication,
    didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
  ) {
    Messaging.messaging().apnsToken = deviceToken
    super.application(application, didRegisterForRemoteNotificationsWithDeviceToken: deviceToken)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    replayMissedMessagingLaunchSetup(engineBridge.pluginRegistry)
    InterfaceStyleChannel.register(messenger: engineBridge.applicationRegistrar.messenger())
    LiveActivityChannel.register(messenger: engineBridge.applicationRegistrar.messenger())
    NextMatchLiveActivityChannel.register(messenger: engineBridge.applicationRegistrar.messenger())
    BookingLiveActivityChannel.register(messenger: engineBridge.applicationRegistrar.messenger())
    HomeWidgetChannel.register(messenger: engineBridge.applicationRegistrar.messenger())
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "NexaQuickActions") {
      QuickActionsChannel.register(with: registrar)
    }
  }

  /// O firebase_messaging só se liga ao toque em push (application delegate,
  /// swizzle do APNs, delegate de notificações) no observer de
  /// `didFinishLaunching`. Com o engine implícito os plugins registram DEPOIS
  /// desse aviso, e o observer nunca rodava: o toque em qualquer push com o app
  /// em segundo plano ou fechado não navegava. Repete o aviso só para o plugin,
  /// e só se ele de fato o perdeu.
  ///
  /// O toque guardado é repassado DEPOIS do aviso: o plugin só devolve a
  /// notificação inicial em `getInitialMessage` se também viu o toque nela
  /// (compara o id da inicial com o da aberta). Encerrar o toque aqui sem
  /// repassar deixava o `getInitialMessage` vazio e o app abria na home.
  private func replayMissedMessagingLaunchSetup(_ registry: FlutterPluginRegistry) {
    let pendingTap = pendingLaunchPushTap
    pendingLaunchPushTap = nil
    defer {
      isEngineReady = true
      if let tap = pendingTap {
        NSLog("[nexaGO push] repassando toque guardado ao plugin")
        super.userNotificationCenter(
          tap.center, didReceive: tap.response,
          withCompletionHandler: tap.completionHandler)
      }
    }
    let plugin = registry.valuePublished(byPlugin: "FLTFirebaseMessagingPlugin") as? NSObject
    messagingPlugin = plugin
    guard didPostFinishLaunching, let plugin else { return }
    let selector = NSSelectorFromString("application_onDidFinishLaunchingNotification:")
    guard plugin.responds(to: selector) else { return }
    var userInfo: [AnyHashable: Any] = [:]
    for (key, value) in launchOptions ?? [:] {
      userInfo[key.rawValue] = value
    }
    if let tap = pendingTap {
      userInfo[UIApplication.LaunchOptionsKey.remoteNotification.rawValue] =
        tap.response.notification.request.content.userInfo
    }
    let note = Notification(
      name: UIApplication.didFinishLaunchingNotification,
      object: UIApplication.shared,
      userInfo: userInfo
    )
    plugin.perform(selector, with: note)
  }
}

/// Toque em notificação guardado até o engine implícito registrar os plugins.
private struct PendingNotificationTap {
  let center: UNUserNotificationCenter
  let response: UNNotificationResponse
  let completionHandler: () -> Void
}

/// Aplica o tema do app (claro/escuro/sistema) às janelas do iOS.
///
/// A barra e a tab bar Liquid Glass são views nativas: o título segue a
/// aparência da janela, não o `Theme` do Flutter. Sem isso, com o iPhone
/// claro e o app escuro, o título saía preto sobre o fundo escuro.
/// Lado Dart: `lib/core/theme/native_interface_style.dart`.
private enum InterfaceStyleChannel {
  private static var style: UIUserInterfaceStyle = .unspecified
  private static var observer: NSObjectProtocol?

  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "nexago/interface_style",
      binaryMessenger: messenger
    )
    channel.setMethodCallHandler { call, result in
      guard call.method == "setInterfaceStyle" else {
        result(FlutterMethodNotImplemented)
        return
      }
      switch call.arguments as? String {
      case "light": style = .light
      case "dark": style = .dark
      default: style = .unspecified
      }
      applyToAllWindows()
      result(nil)
    }

    // Janela que aparece depois (alerta, teclado, cena nova) herda o estilo.
    if observer == nil {
      observer = NotificationCenter.default.addObserver(
        forName: UIWindow.didBecomeVisibleNotification,
        object: nil,
        queue: .main
      ) { note in
        (note.object as? UIWindow)?.overrideUserInterfaceStyle = style
      }
    }
  }

  private static func applyToAllWindows() {
    for scene in UIApplication.shared.connectedScenes {
      guard let windowScene = scene as? UIWindowScene else { continue }
      for window in windowScene.windows {
        window.overrideUserInterfaceStyle = style
      }
    }
  }
}

/// Widget "Próximo jogo" da tela de início: o Dart grava o snapshot da Agenda
/// (`saveAgendaSnapshot`) no App Group que a extensão `NexagoLiveActivities`
/// lê e pede o redesenho. Mesmo JSON do widget Android. Lado Dart:
/// `lib/core/home_widget/agenda_widget_channel.dart`.
private enum HomeWidgetChannel {
  static let appGroup = "group.br.com.nexago.nexagoApp"
  static let key = "agenda_snapshot"

  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "nexago/home_widget", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard call.method == "saveAgendaSnapshot" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let json = (call.arguments as? [String: Any])?["json"] as? String else {
        result(FlutterError(code: "bad_args", message: "json ausente", details: nil))
        return
      }
      guard let defaults = UserDefaults(suiteName: appGroup) else {
        result(FlutterError(code: "no_app_group", message: "App Group indisponível", details: nil))
        return
      }
      defaults.set(json, forKey: key)
      WidgetCenter.shared.reloadAllTimelines()
      result(nil)
    }
  }
}

/// Quick Actions: o menu do toque longo no ícone do app (Tela de Início e Dock).
///
/// O Dart monta os itens e grava com `setItems` (todos dinâmicos). O toque
/// fica guardado em `pending` até o Dart buscar com `takePendingAction`: no
/// cold start ele chega antes do Dart estar pronto. Com o app vivo, o nativo
/// também avisa por `actionAvailable`.
///
/// Registra como plugin no ciclo de vida da cena do Flutter em vez de
/// sobrescrever o `SceneDelegate`: o `FlutterSceneDelegate` implementa esses
/// métodos sem declarar no header, e um override sem `super` engole o ciclo
/// de vida do engine. Lado Dart: `lib/core/quick_actions/quick_actions_channel.dart`.
final class QuickActionsChannel: NSObject, FlutterPlugin, FlutterSceneLifeCycleDelegate {
  private let channel: FlutterMethodChannel
  private var pending: UIApplicationShortcutItem?

  private init(channel: FlutterMethodChannel) {
    self.channel = channel
  }

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "nexago/quick_actions",
      binaryMessenger: registrar.messenger()
    )
    let instance = QuickActionsChannel(channel: channel)
    registrar.addMethodCallDelegate(instance, channel: channel)
    registrar.addApplicationDelegate(instance)
    registrar.addSceneDelegate(instance)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "setItems":
      let raw = call.arguments as? [[String: Any]] ?? []
      UIApplication.shared.shortcutItems = raw.compactMap(Self.shortcutItem(from:))
      result(nil)
    case "takePendingAction":
      guard let item = pending else {
        result(nil)
        return
      }
      pending = nil
      let payload = item.userInfo?.compactMapValues { $0 as? String } ?? [:]
      result(["type": item.type, "payload": payload])
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private static func shortcutItem(from raw: [String: Any]) -> UIApplicationShortcutItem? {
    guard let type = raw["type"] as? String, let title = raw["title"] as? String else {
      return nil
    }
    let icon = (raw["icon"] as? String).map { UIApplicationShortcutIcon(systemImageName: $0) }
    let payload = (raw["payload"] as? [String: String] ?? [:])
      .mapValues { $0 as NSString as NSSecureCoding }
    return UIApplicationShortcutItem(
      type: type,
      localizedTitle: title,
      localizedSubtitle: raw["subtitle"] as? String,
      icon: icon,
      userInfo: payload
    )
  }

  private func receive(_ item: UIApplicationShortcutItem) {
    pending = item
    channel.invokeMethod("actionAvailable", arguments: nil)
  }

  // Cold start: o toque que abriu o app vem nas opções de conexão da cena.
  func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions?
  ) -> Bool {
    if let item = connectionOptions?.shortcutItem {
      receive(item)
    }
    // Não consome a conexão: outros plugins também precisam dela.
    return false
  }

  // App em segundo plano.
  func windowScene(
    _ windowScene: UIWindowScene,
    performActionFor shortcutItem: UIApplicationShortcutItem,
    completionHandler: @escaping (Bool) -> Void
  ) -> Bool {
    receive(shortcutItem)
    completionHandler(true)
    return true
  }

  // Sem cena (não usado hoje, mas o iOS chama aqui se a cena sair do Info.plist).
  func application(
    _ application: UIApplication,
    performActionFor shortcutItem: UIApplicationShortcutItem,
    completionHandler: @escaping (Bool) -> Void
  ) -> Bool {
    receive(shortcutItem)
    completionHandler(true)
    return true
  }
}
