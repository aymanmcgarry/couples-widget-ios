import StoreKitTest
import XCTest

/// The main screens in the other languages and regions.
final class LanguageTests: ScreenTests {
    func testOtherRegions() {
        checksAccess = false
        for (language, region) in [("da", "da_DK"), ("th", "th_TH")] {
            start("together", ["-AppleLanguages", "(\(language))", "-AppleLocale", region])
            see("your day", "R \(region)")
            app.terminate()
        }
    }

    func testSpanish() { walk("es-MX", first: "Lejos", main: "Muéstrale tu día a Maya", album: "Todas las fotos", albumTitle: "Tú y Maya", back: "Atrás", settings: "Configuración", offer: "lado a lado", waiting: "Guardando el lugar", ended: "Ya no están") }
    func testPortuguese() { walk("pt-BR", first: "Longe", main: "Mostre seu dia para Maya", album: "Todas as fotos", albumTitle: "Você e Maya", back: "Voltar", settings: "Ajustes", offer: "lado a lado", waiting: "Guardando", ended: "Vocês não estão") }
    func testJapanese() { walk("ja", first: "離れていても", main: "Mayaに今日を見せる", album: "すべての写真", albumTitle: "あなたとMaya", back: "戻る", settings: "設定", offer: "となり同士に", waiting: "お相手を", ended: "共有は") }
    func testGerman() { walk("de", first: "Weit weg", main: "Zeig Maya deinen Tag", album: "Alle Fotos", albumTitle: "Du und Maya", back: "Zurück", settings: "Einstellungen", offer: "Seite an Seite", waiting: "Der Platz", ended: "Ihr teilt") }
    func testFrench() { walk("fr", first: "Loin,", main: "Montre ta journée à Maya", album: "Toutes les photos", albumTitle: "Toi et Maya", back: "Retour", settings: "Réglages", offer: "côte à côte", waiting: "Sa place", ended: "Le partage") }
    func testSpanishInSpain() { walk("es-ES", first: "Lejos", main: "Enséñale tu día a Maya", album: "Todas las fotos", albumTitle: "Tú y Maya", back: "Atrás", settings: "Ajustes", offer: "lado a lado", waiting: "Guardando el sitio", ended: "Ya no estáis") }
    func testItalian() { walk("it", first: "Lontani", main: "Mostra la tua giornata a Maya", album: "Tutte le foto", albumTitle: "Tu e Maya", back: "Indietro", settings: "Impostazioni", offer: "fianco a fianco", waiting: "Il posto", ended: "La condivisione") }
    func testKorean() { walk("ko", first: "멀리 있어도", main: "Maya님에게 내 하루 보여 주기", album: "모든 사진", albumTitle: "나와 Maya님", back: "뒤로", settings: "설정", offer: "나란히", waiting: "자리를", ended: "공유가") }
    func testTraditionalChinese() { walk("zh-Hant", first: "相隔再遠", main: "讓Maya看看你的一天", album: "所有照片", albumTitle: "你和Maya", back: "返回", settings: "設定", offer: "肩並肩", waiting: "幫另一半", ended: "你們已經") }

    /// The main screens in one language, with a picture of each. The prices only show on iOS 26.2.
    private func walk(_ language: String, first: String, main: String, album: String, albumTitle: String, back: String, settings: String, offer: String, waiting: String, ended: String) {
        checksAccess = false
        executionTimeAllowance = 300
        let speaks = ["-AppleLanguages", "(\(language))", "-AppleLocale", language.replacingOccurrences(of: "-", with: "_")]
        let shop = try? SKTestSession(configurationFileNamed: "Plus")
        shop?.resetToDefaultState()
        shop?.clearTransactions()
        start("new", speaks)
        see(first, "\(language) 1 First open")
        app.terminate()
        start("waiting", speaks)
        see(waiting, "\(language) 2 Waiting")
        app.terminate()
        start("ended", speaks)
        see(ended, "\(language) 3 Ended")
        app.terminate()
        start("together", speaks)
        see(main, "\(language) 4 Main")
        tap(album)
        see(albumTitle, "\(language) 5 Album")
        tap(back)
        tap(settings)
        see("Plus", "\(language) 6 Settings")
        tap("Plus")
        see(offer, "\(language) 7 Offer")
    }

    /// Apple's stand-in for a long language: every translated text is shown twice. Text shown once can't be translated.
    func testLongerLanguages() {
        checksAccess = false
        let double = ["-NSDoubleLocalizedStrings", "YES"]
        for (scene, first, picture) in [("new", "Far apart", "D1 First open"), ("together", "Maya", "D2 Main"), ("waiting", "Saving them", "D3 Waiting"), ("ended", "Sharing has", "D4 Ended")] {
            start(scene, double)
            see(first, picture)
            app.terminate()
        }
        start("together", double)
        tap("Settings")
        see("Your name", "D5 Settings")
        tap("Plus")
        see("side by side", "D6 Offer")
    }
}
