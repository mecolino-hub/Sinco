import AVFoundation
import Combine
import SwiftUI
import UIKit

enum Seme: String, CaseIterable, Identifiable, Hashable, Codable {
    case denari = "Denari"
    case coppe = "Coppe"
    case spade = "Spade"
    case bastoni = "Bastoni"

    var id: String { rawValue }

    var simbolo: String {
        switch self {
        case .denari: return "🪙"
        case .coppe: return "🏆"
        case .spade: return "⚔️"
        case .bastoni: return "🪵"
        }
    }

    var colore: Color {
        switch self {
        case .denari: return Color(red: 0.72, green: 0.53, blue: 0.04)
        case .coppe: return Color(red: 0.69, green: 0.23, blue: 0.18)
        case .spade: return Color(red: 0.18, green: 0.37, blue: 0.54)
        case .bastoni: return Color(red: 0.18, green: 0.49, blue: 0.20)
        }
    }
}

struct Carta: Identifiable, Hashable, Codable {
    let valore: Int
    let seme: Seme

    var id: String { "\(valore)-\(seme.rawValue)" }

    var nomeValore: String {
        switch valore {
        case 1: return "Asso"
        case 2: return "Due"
        case 3: return "Tre"
        case 4: return "Quattro"
        case 5: return "Cinque"
        case 6: return "Sei"
        case 7: return "Sette"
        case 8: return "Fante"
        case 9: return "Cavallo"
        case 10: return "Re"
        default: return "\(valore)"
        }
    }

    var sigla: String {
        switch valore {
        case 1: return "A"
        case 8: return "F"
        case 9: return "C"
        case 10: return "R"
        default: return "\(valore)"
        }
    }

    var nome: String { "\(nomeValore) di \(seme.rawValue)" }

    static func mazzoCompleto() -> [Carta] {
        Seme.allCases.flatMap { seme in
            (1...10).map { Carta(valore: $0, seme: seme) }
        }
    }
}

struct Combinazione: Identifiable {
    let nome: String
    let descrizione: String
    let caselle: [Int]
    var id: String { nome }
}

struct Giocatore: Identifiable, Codable, Hashable {
    var id = UUID()
    var nome: String
    var cartelle: Int
}

struct StatoSalvato: Codable {
    var mazzoScelto: String
    var mazzo: [Carta]
    var estratte: [Carta]
    var voceAttiva: Bool
    var premiAssegnati: [String]
    var intervallo: Double
    var combinazioneSelezionata: String
    var giocatori: [Giocatore]?
    var segnate: [String]?
    var annunciate: [String]?
    var finePartitaScelta: String?
    var primiVincitori: [String: [String]]?
    var primeCaselle: [String: [Int]]?
    var partitaIniziata: Bool?
}

final class Voce: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    private let sintetizzatore = AVSpeechSynthesizer()
    private var fraseFinale: AVSpeechUtterance?
    private var alTermine: (() -> Void)?

    override init() {
        super.init()
        sintetizzatore.delegate = self
    }

    func dici(_ testo: String) {
        fraseFinale = nil
        alTermine = nil
        sintetizzatore.stopSpeaking(at: .immediate)
        let frase = AVSpeechUtterance(string: testo)
        frase.voice = AVSpeechSynthesisVoice(language: "it-IT")
        frase.rate = AVSpeechUtteranceDefaultSpeechRate * 0.92
        sintetizzatore.speak(frase)
    }

    func diciFinale(_ testo: String, alTermine: @escaping () -> Void) {
        sintetizzatore.stopSpeaking(at: .immediate)
        let frase = AVSpeechUtterance(string: testo)
        frase.voice = AVSpeechSynthesisVoice(language: "it-IT")
        frase.rate = AVSpeechUtteranceDefaultSpeechRate * 0.92
        fraseFinale = frase
        self.alTermine = alTermine
        sintetizzatore.speak(frase)
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        guard utterance === fraseFinale else { return }
        fraseFinale = nil
        let azione = alTermine
        alTermine = nil
        DispatchQueue.main.async { azione?() }
    }
}

struct ContentView: View {
    @StateObject private var voce = Voce()
    @State private var mazzoScelto = "Napoletane"
    @State private var mazzo: [Carta] = Carta.mazzoCompleto().shuffled()
    @State private var estratte: [Carta] = []
    @State private var voceAttiva = true
    @State private var premiAssegnati: Set<String> = []
    @State private var mostraConferma = false
    @State private var automatico = false
    @State private var intervallo: Double = 6
    @State private var contoAllaRovescia = 6
    @State private var combinazioneSelezionata = "Centro"
    @State private var messaggioVerifica = ""
    @State private var scalaCarta: CGFloat = 1
    @State private var caricato = false
    @State private var giocatori: [Giocatore] = []
    @State private var nuovoNome = ""
    @State private var nuoveCartelle = 1
    @State private var segnate: Set<String> = []
    @State private var annunciate: Set<String> = []
    @State private var partitaFinita = false
    @State private var finePartitaScelta = "Sinco"
    @State private var partitaIniziata = false
    @State private var tokenFinePartita = 0
    @State private var primiVincitori: [String: [String]] = [:]
    @State private var primeCaselle: [String: [Int]] = [:]

    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private let combinazioni = [
        Combinazione(nome: "Centro", descrizione: "La carta in mezzo alla cartella", caselle: [12]),
        Combinazione(nome: "Poker", descrizione: "Le prime 4 carte della prima riga, stesso valore", caselle: [0, 1, 2, 3]),
        Combinazione(nome: "Angolo", descrizione: "Le 4 carte ai vertici della cartella", caselle: [0, 4, 20, 24]),
        Combinazione(nome: "Rombo", descrizione: "Le 4 carte intorno al centro", caselle: [7, 11, 13, 17]),
        Combinazione(nome: "Sinco", descrizione: "5 carte di fila: una diagonale, la prima o l'ultima riga, la prima o l'ultima colonna", caselle: [0, 6, 12, 18, 24])
    ]

    private func coloreMazzo(_ mazzo: String) -> Color {
        switch mazzo {
        case "Napoletane": return Color(red: 0.66, green: 0.20, blue: 0.15)
        case "Piacentine": return Color(red: 0.10, green: 0.32, blue: 0.46)
        case "Siciliane": return Color(red: 0.85, green: 0.45, blue: 0.05)
        case "Bergamasche": return Color(red: 0.15, green: 0.45, blue: 0.25)
        case "Bresciane": return Color(red: 0.45, green: 0.20, blue: 0.55)
        default: return Color(red: 0.00, green: 0.45, blue: 0.50)
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                VStack(spacing: 2) {
                    Text("SINCO")
                        .font(.system(size: 32, weight: .bold))
                        .foregroundColor(Color(red: 0.98, green: 0.91, blue: 0.62))
                    Text("Il gioco delle 5 combinazioni")
                        .foregroundColor(.white)
                }

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8),
                                    GridItem(.flexible(), spacing: 8),
                                    GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    ForEach(["Napoletane", "Piacentine", "Siciliane",
                             "Bergamasche", "Bresciane", "Romagnole"], id: \.self) { mazzo in
                        Button {
                            mazzoScelto = mazzo
                        } label: {
                            Text(mazzo)
                                .font(.subheadline.bold())
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(mazzoScelto == mazzo ? coloreMazzo(mazzo) : Color.white)
                                .foregroundColor(mazzoScelto == mazzo ? Color.white : Color.black)
                                .cornerRadius(10)
                        }
                    }
                }
                .padding(4)
                .background(Color.white.opacity(0.92))
                .cornerRadius(12)

                CartaView(carta: estratte.last, mazzoScelto: mazzoScelto)
                    .allowsHitTesting(false)
                    .scaleEffect(scalaCarta * 0.78)
                    .frame(height: 328)
                    .animation(.spring(response: 0.28, dampingFraction: 0.65), value: scalaCarta)
                    .animation(.easeInOut(duration: 0.25), value: mazzoScelto)

                Text(estratte.last?.nome ?? "Pronto")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)

                Text("Estratte \(estratte.count) su 40 · rimaste \(mazzo.count)")
                    .foregroundColor(.white.opacity(0.85))

                Button(action: estrai) {
                    Text(mazzo.isEmpty ? "MAZZO FINITO" : (partitaFinita ? "PARTITA TERMINATA" : "ESTRAI CARTA"))
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .background(mazzo.isEmpty ? Color.gray : Color(red: 0.66, green: 0.20, blue: 0.15))
                .foregroundColor(.white)
                .cornerRadius(14)
                .disabled(mazzo.isEmpty || partitaFinita)

                HStack(spacing: 10) {
                    Button("Ripeti") {
                        if let ultima = estratte.last { voce.dici(ultima.nome) }
                    }
                    Button("Annulla ultima", action: annullaUltima)
                        .foregroundColor(.white)
                        .disabled(estratte.isEmpty)
                    Button("Mescola") {
                        if estratte.isEmpty || estratte.count == 40 {
                            nuovaPartita()
                        } else {
                            mostraConferma = true
                        }
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(Color.white.opacity(0.22))

                Toggle("Voce che annuncia la carta", isOn: $voceAttiva)
                    .foregroundColor(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.white.opacity(0.12))
                    .cornerRadius(12)

                estrazioneAutomatica
                sezioneFinePartita
                sezioneGiocatori
                sezioneCartelle
                tabellone
                cronologia
                premi
                regole
            }
            .padding()
        }
        .background(Color(red: 0.09, green: 0.25, blue: 0.17).ignoresSafeArea())
        .preferredColorScheme(.light)
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            if !caricato {
                carica()
                caricato = true
            }
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            automatico = false
        }
        .onReceive(timer) { _ in tickAutomatico() }
        .onChange(of: estratte) { _ in salva() }
        .onChange(of: mazzoScelto) { _ in salva() }
        .onChange(of: voceAttiva) { _ in salva() }
        .onChange(of: premiAssegnati) { _ in salva() }
        .onChange(of: combinazioneSelezionata) { _ in salva() }
        .onChange(of: segnate) { _ in salva() }
        .onChange(of: intervallo) { _ in
            contoAllaRovescia = Int(intervallo)
            salva()
        }
        .confirmationDialog("Rimescolare tutto e ricominciare?",
                            isPresented: $mostraConferma,
                            titleVisibility: .visible) {
            Button("Nuova partita", role: .destructive) { nuovaPartita() }
            Button("Annulla", role: .cancel) { }
        }
    }



    // Cartelle originali Sinco, trascritte dalle foto: D=Denari C=Coppe B=Bastoni S=Spade.
    private static let cartelleOriginali: [Int: String] = [
        1: "1D 1S 1B 1C 10D 10S 10B 10C 2D 2S 2B 2C 7D 3D 3S 3B 3C 4D 4S 4B 4C 5C 6B 7C 9S",
        2: "2D 2S 2B 2C 9D 9S 9B 9C 3D 3S 3B 3C 8D 4S 4D 4B 4C 5D 5S 5B 5C 6S 6B 8C 10B",
        3: "3S 3D 3B 3C 8D 8S 8B 8C 4D 4S 4B 4C 9D 5D 5S 5B 5C 6D 6S 6B 6C 1C 7S 10C 9B",
        4: "4D 4S 4B 4C 7D 7S 7B 7C 5D 5S 5B 5C 10D 6D 6S 6B 6C 8D 8S 8B 8C 1B 3C 9S 10S",
        5: "5D 5S 5B 5C 6D 6S 6B 6C 10D 10B 10S 10C 4D 7D 7S 7B 7C 1D 1S 1B 1C 2S 3B 4S 8C",
        6: "6D 6S 6B 6C 5D 4S 5B 5C 1D 1S 1B 1C 3D 8D 8S 2D 8C 8B 2S 2B 2C 3B 4B 7S 9C",
        7: "7D 7S 7B 7C 4D 4S 4B 4C 9D 9S 9B 9C 1D 10D 10S 10C 10B 3D 3S 3B 3C 2B 6D 5S 2S",
        8: "8D 8S 8B 8C 3D 3S 3B 3C 1D 6S 4B 10S 6D 2D 2S 2B 2C 9D 9S 9B 9C 1S 4C 5C 7D",
        9: "9D 9S 9B 9C 2D 2S 2B 2C 7D 7S 7B 7C 5D 1S 1D 1B 1C 10D 10S 10B 10C 3S 5B 6C 8B",
        10: "10D 10S 10B 10C 1D 1S 1B 1C 6D 6S 6B 6C 2D 9D 9S 9B 9C 7D 7S 7B 7C 2C 3S 5S 8S"
    ]
    private func cartella(numero: Int) -> [Carta] {
        let testo = Self.cartelleOriginali[numero] ?? Self.cartelleOriginali[1]!
        return testo.split(separator: " ").map { codice in
            let seme: Seme
            switch codice.last {
            case "D": seme = .denari
            case "C": seme = .coppe
            case "B": seme = .bastoni
            default: seme = .spade
            }
            return Carta(valore: Int(codice.dropLast()) ?? 1, seme: seme)
        }
    }
    private var lineeCombinazioni: some View {
        GeometryReader { geo in
            let cw = (geo.size.width - 16) / 5
            let ch = (geo.size.height - 16) / 5
            func centro(_ i: Int) -> CGPoint {
                CGPoint(x: CGFloat(i % 5) * (cw + 4) + cw / 2, y: CGFloat(i / 5) * (ch + 4) + ch / 2)
            }
            return Path { p in
                for (a, b) in [(0, 24), (4, 20), (0, 4), (20, 24), (0, 20), (4, 24), (7, 11), (11, 17), (17, 13), (13, 7)] {
                    p.move(to: centro(a)); p.addLine(to: centro(b))
                }
            }.stroke(Color.black.opacity(0.55), lineWidth: 1.5)
        }.allowsHitTesting(false)
    }
    private var lineeSinco: [[Int]] {
        // Sinco: solo le due diagonali, la prima e l'ultima riga, la prima e l'ultima colonna.
        [
            [0, 6, 12, 18, 24],   // diagonale
            [4, 8, 12, 16, 20],   // diagonale
            [0, 1, 2, 3, 4],      // prima riga
            [20, 21, 22, 23, 24], // ultima riga
            [0, 5, 10, 15, 20],   // prima colonna
            [4, 9, 14, 19, 24]    // ultima colonna
        ]
    }
    private func vincite(cartella: [Carta]) -> [(nome: String, caselle: [Int])] {
        let u = Set(estratte).union(Carta.mazzoCompleto().filter { segnate.contains($0.id) })
        func ok(_ c: [Int]) -> Bool { c.allSatisfy { u.contains(cartella[$0]) } }
        var r: [(String,[Int])] = []
        if ok([12]) { r.append(("CENTRO",[12])) }
        if ok([0,1,2,3]) { r.append(("POKER",[0,1,2,3])) }
        if ok([0,4,20,24]) { r.append(("ANGOLO",[0,4,20,24])) }
        if ok([7,11,13,17]) { r.append(("ROMBO",[7,11,13,17])) }
        for linea in lineeSinco where ok(linea) { r.append(("SINCO",linea)) }
        return r
    }
    private var assegnazioni: [(nome: String, numero: Int)] {
        var lista: [(String,Int)] = []; var n = 1
        for g in giocatori { for _ in 0..<g.cartelle { if n <= 10 { lista.append((g.nome,n)); n += 1 } } }
        return lista
    }
    private var sezioneCartelle: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("CARTELLE IN GIOCO").font(.headline).foregroundColor(.white)
            if giocatori.isEmpty {
                Text("Aggiungi un giocatore qui sopra: le sue cartelle compaiono qui e le vincite si evidenziano da sole a ogni carta estratta.")
                    .font(.subheadline).foregroundColor(.white.opacity(0.85))
            }
            ForEach(Array(assegnazioni.enumerated()), id: \.offset) { item in
                vistaCartella(giocatore: item.element.nome, numero: item.element.numero)
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    private func linkCartelle(giocatore: String) -> String {
        let numeri = assegnazioni.filter { $0.nome == giocatore }.map { $0.numero }
        let oggetto: [String: Any] = ["g": giocatore, "m": mazzoScelto, "c": numeri]
        let dati = (try? JSONSerialization.data(withJSONObject: oggetto)) ?? Data()
        let codice = dati.base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
        return "https://mecolino-hub.github.io/Sinco/#" + codice
    }
    private func testoCartella(giocatore: String, numero: Int) -> String { let c = cartella(numero: numero); var t = "SINCO · \(giocatore) · Cartella \(numero)\n"; for r in 0..<5 { t += (0..<5).map { c[r*5+$0].nome }.joined(separator: " | ") + "\n" }; return t }
    private func vistaCartella(giocatore: String, numero: Int) -> some View {
        let carte = cartella(numero: numero)
        let vinte = vincite(cartella: carte)
        let vincenti = Set(vinte.flatMap { $0.caselle })
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("\(giocatore) · Cartella \(numero)").font(.headline)
                Spacer()
                Text("Poker di \(Carta(valore: numero, seme: .denari).nomeValore)").font(.caption).foregroundColor(.secondary)
                ShareLink(item: linkCartelle(giocatore: giocatore)) { Image(systemName: "square.and.arrow.up") }
            }
            if !vinte.isEmpty {
                Text("🏆 " + Array(Set(vinte.map { $0.nome })).sorted().joined(separator: " · "))
                    .font(.headline).foregroundColor(.white).frame(maxWidth: .infinity).padding(.vertical, 8)
                    .background(Color(red: 0.72, green: 0.53, blue: 0.04)).cornerRadius(10)
            }
            VStack(spacing: 4) {
                ForEach(0..<5, id: \.self) { riga in
                    HStack(spacing: 4) {
                        ForEach(0..<5, id: \.self) { colonna in
                            let i = riga * 5 + colonna; let carta = carte[i]
                            let uscita = estratte.contains(carta) || segnate.contains(carta.id); let vincente = vincenti.contains(i)
                            MiniCartaView(carta: carta, mazzoScelto: mazzoScelto)
                                .frame(maxWidth: .infinity).frame(height: 84)
                                .overlay(uscita ? Color.green.opacity(vincente ? 0.15 : 0.38) : Color.clear)
                                .overlay(alignment: .topTrailing) {
                                    if uscita { Text(vincente ? "★" : "✓").font(.system(size: 16, weight: .bold)).foregroundColor(vincente ? .yellow : .white).padding(2).background(Color.black.opacity(0.45)).clipShape(Circle()).padding(2) }
                                }
                                .cornerRadius(6)
                                .overlay(RoundedRectangle(cornerRadius: 6).stroke(vincente ? Color.orange : (uscita ? Color.green : Color.gray.opacity(0.4)), lineWidth: vincente ? 4 : (uscita ? 3 : 1)))
                                .onTapGesture { if segnate.contains(carta.id) { segnate.remove(carta.id) } else { segnate.insert(carta.id) } }
                        }
                    }
                }
            }
            .overlay(lineeCombinazioni)
            Text("Tocca una carta per spuntarla a mano · ✓ verde = uscita/spuntata · ★ bordo arancio = vincita").font(.caption2).foregroundColor(.secondary)
        }.padding(12).background(Color(red: 1.0, green: 0.97, blue: 0.91)).cornerRadius(14)
    }

    private var totaleCartelle: Int { giocatori.reduce(0) { $0 + $1.cartelle } }
    private var cartelleLibere: Int { max(0, 10 - totaleCartelle) }

    private var sezioneFinePartita: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("FINE PARTITA").font(.headline).foregroundColor(.white)
            HStack(spacing: 10) {
                ForEach(["Sinco", "Tutte"], id: \.self) { scelta in
                    Button {
                        finePartitaScelta = scelta
                        salva()
                    } label: {
                        Text(scelta == "Sinco" ? "Termina a Sinco" : "Termina a tutte le combinazioni")
                            .font(finePartitaScelta == scelta ? .subheadline.bold() : .subheadline)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(finePartitaScelta == scelta ? Color(red: 0.66, green: 0.20, blue: 0.15) : Color.clear)
                            .foregroundColor(.white)
                            .overlay(
                                RoundedRectangle(cornerRadius: 10)
                                    .stroke(finePartitaScelta == scelta ? Color.clear : Color.white.opacity(0.35), lineWidth: 1)
                            )
                            .cornerRadius(10)
                    }
                    .disabled(partitaIniziata)
                }
            }
            if partitaIniziata {
                Text("Scelta bloccata: la partita è iniziata.").font(.caption).foregroundColor(.white.opacity(0.8))
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.12))
        .cornerRadius(14)
    }

    private var sezioneGiocatori: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("GIOCATORI").font(.headline)
                Spacer()
                Text("\(totaleCartelle)/10 cartelle")
                    .font(.subheadline.bold())
                    .foregroundColor(totaleCartelle == 10 ? .green : .secondary)
            }
            Text(cartelleLibere == 0 ? "Tutte le 10 cartelle sono assegnate" : "Cartelle ancora libere: \(cartelleLibere). Se siete in meno di 10, chi vuole puo' prenderne piu' di una.")
                .font(.caption).foregroundColor(.secondary)

            HStack(spacing: 8) {
                TextField("Nome giocatore", text: $nuovoNome)
                    .textFieldStyle(.roundedBorder)
                Stepper(value: $nuoveCartelle, in: 1...max(1, cartelleLibere)) {
                    Text("\(nuoveCartelle) \(nuoveCartelle == 1 ? "cartella" : "cartelle")")
                        .font(.subheadline.bold()).frame(minWidth: 78)
                }
                .fixedSize()
            }
            Button {
                let nome = nuovoNome.trimmingCharacters(in: .whitespaces)
                guard !nome.isEmpty, cartelleLibere > 0 else { return }
                giocatori.append(Giocatore(nome: nome, cartelle: min(nuoveCartelle, cartelleLibere)))
                nuovoNome = ""; nuoveCartelle = 1; salva()
            } label: {
                Label("Aggiungi giocatore", systemImage: "person.badge.plus")
                    .frame(maxWidth: .infinity).padding(.vertical, 10)
            }
            .buttonStyle(.borderedProminent)
            .disabled(nuovoNome.trimmingCharacters(in: .whitespaces).isEmpty || cartelleLibere == 0)
            if !giocatori.isEmpty {
                HStack {
                    Text("Per cambiare giocatore tocca il suo nome e riscrivilo.").font(.caption).foregroundColor(.secondary)
                    Spacer()
                    Button("Azzera giocatori", role: .destructive) { giocatori = []; segnate = []; salva() }.font(.caption.bold())
                }
            }

            ForEach($giocatori) { $giocatore in
                HStack(spacing: 8) {
                    Image(systemName: "person.fill").foregroundColor(.secondary)
                    TextField("Nome", text: $giocatore.nome).font(.body.bold()).lineLimit(1).onSubmit { salva() }
                    Spacer()
                    Stepper(value: $giocatore.cartelle, in: 1...(giocatore.cartelle + cartelleLibere)) {
                        Text("\(giocatore.cartelle)").font(.headline).frame(minWidth: 24)
                    }
                    .fixedSize()
                    .onChange(of: giocatore.cartelle) { _ in salva() }
                    Button(role: .destructive) {
                        giocatori.removeAll { $0.id == giocatore.id }; salva()
                    } label: { Image(systemName: "trash") }
                }
                .padding(8).background(Color.white).cornerRadius(10)
            }
        }
        .padding(12).frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(red: 1.0, green: 0.97, blue: 0.91)).cornerRadius(14)
    }

    private var estrazioneAutomatica: some View {
        VStack(spacing: 10) {
            HStack {
                Text("Estrazione automatica")
                    .font(.headline)
                    .foregroundColor(.white)
                Spacer()
                if automatico {
                    Text("prossima tra \(contoAllaRovescia)s")
                        .foregroundColor(Color(red: 0.98, green: 0.91, blue: 0.62))
                        .font(.headline)
                }
            }

            Stepper(value: $intervallo, in: 3...30, step: 1) {
                Text("Ogni \(Int(intervallo)) secondi")
                    .foregroundColor(.white)
            }

            Button {
                if automatico {
                    automatico = false
                } else {
                    automatico = true
                    estrai()
                }
            } label: {
                Text(automatico ? "FERMA AUTOMATICA" : "AVVIA AUTOMATICA")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            }
            .background(automatico ? Color.gray : Color(red: 0.85, green: 0.45, blue: 0.10))
            .foregroundColor(.white)
            .cornerRadius(12)
            .disabled(mazzo.isEmpty && !automatico)
        }
        .padding(12)
        .background(Color.white.opacity(0.12))
        .cornerRadius(12)
    }

    private var tabellone: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("TABELLONE · carte uscite")
                .font(.headline)
                .foregroundColor(.primary)
            Text("Tocca una casella per verificare se la carta è già uscita")
                .font(.caption)
                .foregroundColor(.secondary)

            ForEach(Seme.allCases) { seme in
                HStack(spacing: 1) {
                    Text(seme.rawValue)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(seme.colore)
                        .frame(width: 54, alignment: .leading)

                    ForEach(1...10, id: \.self) { valore in
                        let carta = Carta(valore: valore, seme: seme)
                        let uscita = estratte.contains(carta)
                        let ultima = estratte.last == carta
                        Button {
                            messaggioVerifica = uscita
                                ? "\(carta.nome): già uscita"
                                : "\(carta.nome): non ancora uscita"
                            if voceAttiva { voce.dici(messaggioVerifica) }
                        } label: {
                            Text(carta.sigla)
                                .font(.system(size: 12, weight: .bold))
                                .frame(width: 25, height: 30)
                                .background(ultima ? Color.red.opacity(0.55) : (uscita ? seme.colore : Color.white))
                                .foregroundColor(uscita ? Color.white : Color.gray)
                                .cornerRadius(4)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if !messaggioVerifica.isEmpty {
                Text(messaggioVerifica)
                    .font(.subheadline)
                    .fontWeight(.semibold)
            }
        }
        .padding(12)
        .background(Color(red: 1.0, green: 0.97, blue: 0.91))
        .cornerRadius(14)
    }

    private var testoCronologia: String {
        estratte.enumerated()
            .map { "\($0.offset + 1). \($0.element.nome)" }
            .joined(separator: "\n")
    }

    private var cronologia: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("CRONOLOGIA")
                    .font(.headline)
                Spacer()
                if !estratte.isEmpty {
                    ShareLink(item: testoCronologia) {
                        Label("Condividi", systemImage: "square.and.arrow.up")
                            .font(.subheadline)
                    }
                }
            }
            if estratte.isEmpty {
                Text("Nessuna carta estratta")
                    .foregroundColor(.secondary)
            } else {
                ForEach(Array(estratte.enumerated().reversed()), id: \.offset) { item in
                    Text("\(item.offset + 1). \(item.element.nome)")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(red: 1.0, green: 0.97, blue: 0.91))
        .cornerRadius(14)
    }

    private func passoRegola(_ numero: Int, _ titolo: String, _ testo: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(numero)")
                .font(.headline)
                .foregroundColor(.white)
                .frame(width: 30, height: 30)
                .background(Color(red: 0.66, green: 0.20, blue: 0.15))
                .clipShape(Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(titolo)
                    .font(.headline)
                Text(testo)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            Spacer()
        }
    }

    private var regole: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("REGOLE · COME SI GIOCA")
                .font(.headline)
            Text("Da 4 a 10 giocatori. Servono pochi minuti per imparare, il resto è fortuna e allegria.")
                .font(.subheadline)
                .foregroundColor(.secondary)

            passoRegola(1, "Nella scatola",
                        "10 cartelle da 25 figure, 5 contenitori, le fiche per coprire le carte e un mazzo di carte napoletane. Ci sono cartelle per un massimo di 10 giocatori.")
            passoRegola(2, "Il montepremi",
                        "La somma ricavata dalla vendita delle cartelle si divide in parti uguali nei 5 contenitori: Centro, Poker, Angolo, Rombo e Sinco. Sono i premi in palio.")
            passoRegola(3, "Il conduttore",
                        "Uno dei giocatori fa il conduttore: prende il mazzo, lo mescola e scopre le carte una alla volta, chiamandole ad alta voce. Con questa app gli basta premere ESTRAI CARTA.")
            passoRegola(4, "Si coprono le figure",
                        "Chi ha sulla propria cartella la figura chiamata la copre con una fiche. Il conduttore continua a chiamare le carte.")
            passoRegola(5, "Si vince",
                        "Chi per primo completa la combinazione in palio vince il premio nel contenitore corrispondente. Le 5 combinazioni sono quelle qui sopra: toccane una per vedere le caselle sulla mini cartella.")

            VStack(alignment: .leading, spacing: 6) {
                Text("Con il Sinco il gioco termina, anche se qualche contenitore è ancora pieno.")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                Text("Per ricominciare, un nuovo giocatore fa il conduttore, ritira di nuovo le puntate e le divide in parti uguali nei 5 contenitori. Se vuoi chiudere la partita, completa tutte e cinque le vincite e svuota tutti i contenitori.")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.red.opacity(0.08))
            .cornerRadius(10)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(red: 1.0, green: 0.97, blue: 0.91))
        .cornerRadius(14)
    }

    private var premi: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("LE 5 COMBINAZIONI · premi assegnati")
                .font(.headline)
            Text("Tocca una combinazione per vedere le caselle sulla mini cartella. Il quadratino diventa verde solo quando la combinazione è stata fatta.")
                .font(.caption)
                .foregroundColor(.secondary)

            miniCartella

            ForEach(combinazioni) { combinazione in
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: combinazioneFatta(combinazione.nome) ? "checkmark.square.fill" : "square")
                        .foregroundColor(combinazioneFatta(combinazione.nome) ? .green : .primary)
                        .font(.title3)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(combinazione.nome).font(.headline)
                        Text(combinazione.descrizione)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                }
                .padding(6)
                .background(combinazione.nome == combinazioneSelezionata
                            ? Color.red.opacity(0.12)
                            : Color.clear)
                .cornerRadius(8)
                .contentShape(Rectangle())
                .onTapGesture { combinazioneSelezionata = combinazione.nome }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(red: 1.0, green: 0.97, blue: 0.91))
        .cornerRadius(14)
    }

    private var combinazioneCorrente: Combinazione {
        combinazioni.first { $0.nome == combinazioneSelezionata } ?? combinazioni[0]
    }

    private func combinazioneFatta(_ nome: String) -> Bool {
        annunciate.contains("TIPO-" + nome.uppercased())
    }
    private var vincitoriCombinazione: [String] { primiVincitori[combinazioneCorrente.nome.uppercased()] ?? [] }
    private var caselleFatte: Set<Int> { Set(primeCaselle[combinazioneCorrente.nome.uppercased()] ?? []) }
    private var miniCartella: some View {
        VStack(spacing: 6) {
            Text("Mini cartella: \(combinazioneCorrente.nome)" + (vincitoriCombinazione.isEmpty ? "" : " · FATTO da " + vincitoriCombinazione.joined(separator: ", ")))
                .font(.subheadline)
                .fontWeight(.semibold)

            VStack(spacing: 4) {
                ForEach(0..<5, id: \.self) { riga in
                    HStack(spacing: 4) {
                        ForEach(0..<5, id: \.self) { colonna in
                            let indice = riga * 5 + colonna
                            let evidenziata = combinazioneCorrente.caselle.contains(indice); let fatta = caselleFatte.contains(indice)
                            ZStack {
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(fatta ? Color(red: 0.85, green: 0.45, blue: 0.05) : (evidenziata ? Color(red: 0.66, green: 0.20, blue: 0.15) : Color.white))
                                RoundedRectangle(cornerRadius: 6)
                                    .stroke(Color.gray.opacity(0.45), lineWidth: 1)
                                if indice == 12 {
                                    Text("★")
                                        .foregroundColor(evidenziata ? Color.white : Color.gray)
                                }
                            }
                            .frame(width: 38, height: 38)
                        }
                    }
                }
            }

            if combinazioneCorrente.nome == "Sinco" {
                Text("Vale in diagonale, sulla prima e ultima riga, sulla prima e ultima colonna")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
    }

    private func estrai() {
        guard !partitaFinita else { return }
        guard let carta = mazzo.popLast() else {
            automatico = false
            return
        }
        let prima = Set(assegnazioni.flatMap { a in vincite(cartella: cartella(numero: a.numero)).map { "\(a.nome)-\(a.numero)-\($0.nome)" } })
        partitaIniziata = true
        estratte.append(carta)
        let nuove = assegnazioni.flatMap { a in vincite(cartella: cartella(numero: a.numero)).map { (chiave: "\(a.nome)-\(a.numero)-\($0.nome)", nome: $0.nome, giocatore: a.nome, caselle: $0.caselle, testo: "\($0.nome) per \(a.nome), cartella \(a.numero)") } }.filter { !prima.contains($0.chiave) && !annunciate.contains($0.chiave) && !annunciate.contains("TIPO-" + $0.nome) }
        for v in nuove {
            annunciate.insert(v.chiave); annunciate.insert("TIPO-" + v.nome); premiAssegnati.insert(v.nome.capitalized)
            if primiVincitori[v.nome] == nil {
                let primi = nuove.filter { $0.nome == v.nome }
                var nomi: [String] = []
                for p in primi where !nomi.contains(p.giocatore) { nomi.append(p.giocatore) }
                primiVincitori[v.nome] = nomi
                primeCaselle[v.nome] = Array(Set(primi.flatMap { $0.caselle })).sorted()
            }
        }
        if voceAttiva, let v = nuove.first { DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { voce.dici(v.testo) } }
        let tutteFatte = ["CENTRO","POKER","ANGOLO","ROMBO","SINCO"].allSatisfy { annunciate.contains("TIPO-" + $0) }
        if finePartitaScelta == "Sinco", nuove.contains(where: { $0.nome == "SINCO" }) {
            automatico = false; partitaFinita = true
            annunciaFineEAzzera("Partita terminata. Il piatto piange. Iniziate una nuova partita.")
        } else if finePartitaScelta == "Tutte", tutteFatte, !nuove.isEmpty {
            automatico = false; partitaFinita = true
            annunciaFineEAzzera("Partita terminata. Iniziate una nuova partita.")
        }
        salva()
        messaggioVerifica = ""
        contoAllaRovescia = Int(intervallo)
        if mazzo.isEmpty { automatico = false }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        scalaCarta = 0.94
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            scalaCarta = 1
        }
        if voceAttiva { voce.dici(carta.nome) }
    }

    private func annunciaFineEAzzera(_ testo: String) {
        tokenFinePartita += 1
        let token = tokenFinePartita
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.2) {
            guard partitaFinita, token == tokenFinePartita else { return }
            if voceAttiva {
                voce.diciFinale(testo) {
                    guard partitaFinita, token == tokenFinePartita else { return }
                    nuovaPartita()
                }
            } else {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                    guard partitaFinita, token == tokenFinePartita else { return }
                    nuovaPartita()
                }
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 14) {
            guard partitaFinita, token == tokenFinePartita else { return }
            nuovaPartita()
        }
    }

    private func tickAutomatico() {
        guard automatico else { return }
        if mazzo.isEmpty {
            automatico = false
            return
        }
        contoAllaRovescia -= 1
        if contoAllaRovescia <= 0 {
            estrai()
        }
    }

    private func annullaUltima() {
        guard let carta = estratte.popLast() else { return }
        automatico = false
        mazzo.append(carta)
        messaggioVerifica = ""
    }

    private func nuovaPartita() {
        tokenFinePartita += 1
        automatico = false
        mazzo = Carta.mazzoCompleto().shuffled()
        estratte = []
        premiAssegnati = []
        annunciate = []; segnate = []; partitaFinita = false; partitaIniziata = false; primiVincitori = [:]; primeCaselle = [:]
        messaggioVerifica = ""
        contoAllaRovescia = Int(intervallo)
        salva()
    }

    private func salva() {
        guard caricato else { return }
        let stato = StatoSalvato(
            mazzoScelto: mazzoScelto,
            mazzo: mazzo,
            estratte: estratte,
            voceAttiva: voceAttiva,
            premiAssegnati: Array(premiAssegnati),
            intervallo: intervallo,
            combinazioneSelezionata: combinazioneSelezionata,
            giocatori: giocatori,
            segnate: Array(segnate),
            annunciate: Array(annunciate),
            finePartitaScelta: finePartitaScelta,
            primiVincitori: primiVincitori,
            primeCaselle: primeCaselle,
            partitaIniziata: partitaIniziata
        )
        if let dati = try? JSONEncoder().encode(stato) {
            UserDefaults.standard.set(dati, forKey: "sinco-stato-v3")
        }
    }

    private func carica() {
        guard let dati = UserDefaults.standard.data(forKey: "sinco-stato-v3"),
              let stato = try? JSONDecoder().decode(StatoSalvato.self, from: dati),
              stato.mazzo.count + stato.estratte.count == 40,
              Set(stato.mazzo + stato.estratte).count == 40 else {
            return
        }
        mazzoScelto = stato.mazzoScelto
        mazzo = stato.mazzo
        estratte = stato.estratte
        voceAttiva = stato.voceAttiva
        premiAssegnati = Set(stato.premiAssegnati)
        intervallo = min(30, max(3, stato.intervallo))
        contoAllaRovescia = Int(intervallo)
        combinazioneSelezionata = stato.combinazioneSelezionata
        giocatori = stato.giocatori ?? []
        segnate = Set(stato.segnate ?? [])
        annunciate = Set(stato.annunciate ?? [])
        finePartitaScelta = stato.finePartitaScelta ?? "Sinco"
        partitaIniziata = stato.partitaIniziata ?? !stato.estratte.isEmpty
        primiVincitori = stato.primiVincitori ?? [:]
        primeCaselle = stato.primeCaselle ?? [:]
        partitaFinita = (finePartitaScelta == "Sinco" && annunciate.contains("TIPO-SINCO")) || (finePartitaScelta == "Tutte" && ["CENTRO","POKER","ANGOLO","ROMBO","SINCO"].allSatisfy { annunciate.contains("TIPO-" + $0) })
    }
}

struct CartaView: View {
    let carta: Carta?
    let mazzoScelto: String

    private static let foglioNapoletane = caricaFoglio("napoletane")
    private static let foglioPiacentine = caricaFoglio("piacentine")
    private static let foglioSiciliane = caricaFoglio("siciliane")
    private static let foglioBergamasche = caricaFoglio("bergamasche")
    private static let foglioBresciane = caricaFoglio("bresciane")
    private static let foglioRomagnole = caricaFoglio("romagnole")

    private static func caricaFoglio(_ nome: String) -> UIImage? {
        guard let url = Bundle.main.url(forResource: nome, withExtension: "jpg") else {
            return nil
        }
        return UIImage(contentsOfFile: url.path)
    }

    private var foglio: UIImage? {
        switch mazzoScelto {
        case "Piacentine": return Self.foglioPiacentine
        case "Siciliane": return Self.foglioSiciliane
        case "Bergamasche": return Self.foglioBergamasche
        case "Bresciane": return Self.foglioBresciane
        case "Romagnole": return Self.foglioRomagnole
        default: return Self.foglioNapoletane
        }
    }

    private func rigaFoglio(_ seme: Seme) -> Int {
        switch seme {
        case .denari: return 0
        case .coppe: return 1
        case .bastoni: return 2
        case .spade: return 3
        }
    }

    // Ogni mazzo ha le sue proporzioni: il riquadro si adatta alla carta,
    // cosi' non restano bande bianche ai lati ne' sopra e sotto.
    private var rapportoCarta: CGFloat {
        switch mazzoScelto {
        case "Piacentine": return 1090.0 / 2110.0
        case "Siciliane": return 642.0 / 1022.0
        case "Bergamasche": return 544.0 / 1058.0
        case "Bresciane": return 181.0 / 417.0
        case "Romagnole": return 706.0 / 1268.0
        default: return 638.0 / 1127.0
        }
    }

    private var altezzaCarta: CGFloat { 420 }
    private var larghezzaCarta: CGFloat { altezzaCarta * rapportoCarta }

    private func cartaVera(_ carta: Carta, foglio: UIImage) -> some View {
        let larghezza: CGFloat = larghezzaCarta
        let altezza: CGFloat = altezzaCarta
        let colonna = carta.valore - 1
        let riga = rigaFoglio(carta.seme)
        return ZStack(alignment: .topLeading) {
            Image(uiImage: foglio)
                .resizable()
                .frame(width: larghezza * 10, height: altezza * 4)
                .offset(x: -CGFloat(colonna) * larghezza,
                        y: -CGFloat(riga) * altezza)
        }
        .frame(width: larghezza, height: altezza, alignment: .topLeading)
        .clipped()
    }

    private var coloreBordo: Color {
        switch mazzoScelto {
        case "Piacentine": return Color(red: 0.10, green: 0.32, blue: 0.46)
        case "Siciliane": return Color(red: 0.85, green: 0.45, blue: 0.05)
        case "Bergamasche": return Color(red: 0.15, green: 0.45, blue: 0.25)
        case "Bresciane": return Color(red: 0.45, green: 0.20, blue: 0.55)
        case "Romagnole": return Color(red: 0.00, green: 0.45, blue: 0.50)
        default: return Color(red: 0.66, green: 0.20, blue: 0.15)
        }
    }

    private var coloreRetro: Color { coloreBordo }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8)
                .fill(carta == nil ? coloreRetro : Color(red: 0.992, green: 0.98, blue: 0.957))
            if let carta = carta {
                if let foglio = foglio {
                    cartaVera(carta, foglio: foglio)
                } else {
                    faccia(carta)
                }
            } else {
                VStack(spacing: 10) {
                    Text("SINCO")
                        .font(.system(size: 34, weight: .bold))
                        .foregroundColor(Color(red: 0.98, green: 0.91, blue: 0.62))
                    Text(mazzoScelto)
                        .foregroundColor(.white)
                    Text("🪙 🏆 ⚔️ 🪵")
                        .font(.title2)
                }
                .padding(28)
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Color.white.opacity(0.65), lineWidth: 2)
                )
            }
        }
        .frame(width: larghezzaCarta, height: altezzaCarta)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private func faccia(_ carta: Carta) -> some View {
        VStack {
            HStack {
                VStack(spacing: 0) {
                    Text(carta.sigla).font(.title2).bold()
                    Text(carta.seme.simbolo)
                }
                Spacer()
            }

            Spacer()

            if carta.valore <= 7 {
                simboli(carta)
            } else {
                VStack(spacing: 8) {
                    Text(iconaFigura(carta.valore))
                        .font(.system(size: 92))
                        .foregroundColor(carta.seme.colore)
                    Text(carta.seme.simbolo).font(.system(size: 44))
                    Text(carta.nomeValore.uppercased())
                        .font(.title3).bold()
                }
            }

            Spacer()

            HStack {
                Spacer()
                VStack(spacing: 0) {
                    Text(carta.seme.simbolo)
                    Text(carta.sigla).font(.title2).bold()
                }
            }
        }
        .foregroundColor(carta.seme.colore)
        .padding(18)
    }

    private func simboli(_ carta: Carta) -> some View {
        let righe: [Int]
        switch carta.valore {
        case 1: righe = [1]
        case 2: righe = [1, 1]
        case 3: righe = [1, 1, 1]
        case 4: righe = [2, 2]
        case 5: righe = [2, 1, 2]
        case 6: righe = [2, 2, 2]
        default: righe = [2, 1, 2, 2]
        }

        return VStack(spacing: 12) {
            ForEach(Array(righe.enumerated()), id: \.offset) { riga in
                HStack(spacing: 34) {
                    ForEach(0..<riga.element, id: \.self) { _ in
                        Text(carta.seme.simbolo)
                            .font(.system(size: carta.valore == 1 ? 92 : 46))
                    }
                }
            }
        }
    }

    private func iconaFigura(_ valore: Int) -> String {
        switch valore {
        case 8: return "♟"
        case 9: return "♞"
        default: return "♚"
        }
    }
}


struct MiniCartaView: View {
    let carta: Carta
    let mazzoScelto: String
    private static var cache: [String: UIImage] = [:]
    private var nomeFoglio: String {
        switch mazzoScelto {
        case "Piacentine": return "piacentine"
        case "Siciliane": return "siciliane"
        case "Bergamasche": return "bergamasche"
        case "Bresciane": return "bresciane"
        case "Romagnole": return "romagnole"
        default: return "napoletane"
        }
    }
    private var riga: Int { switch carta.seme { case .denari: return 0; case .coppe: return 1; case .bastoni: return 2; case .spade: return 3 } }
    private var immagine: UIImage? {
        let chiave = "\(nomeFoglio)-\(carta.id)"
        if let img = Self.cache[chiave] { return img }
        guard let url = Bundle.main.url(forResource: nomeFoglio, withExtension: "jpg"),
              let foglio = UIImage(contentsOfFile: url.path), let cg = foglio.cgImage else { return nil }
        let w = cg.width / 10, h = cg.height / 4
        guard let ritaglio = cg.cropping(to: CGRect(x: (carta.valore - 1) * w, y: riga * h, width: w, height: h)) else { return nil }
        let piccola = UIImage(cgImage: ritaglio).preparingThumbnail(of: CGSize(width: 160, height: 160 * CGFloat(h) / CGFloat(w))) ?? UIImage(cgImage: ritaglio)
        Self.cache[chiave] = piccola
        return piccola
    }
    var body: some View {
        ZStack {
            Color.white
            if let img = immagine {
                Image(uiImage: img).resizable().scaledToFit()
            } else {
                VStack(spacing: 0) { Text(carta.sigla).bold(); Text(carta.seme.simbolo) }.foregroundColor(carta.seme.colore)
            }
        }
    }
}
