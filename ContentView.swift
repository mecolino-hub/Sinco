import AVFoundation
import SwiftUI

enum Seme: String, CaseIterable, Identifiable, Hashable {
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

struct Carta: Identifiable, Hashable {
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
    var id: String { nome }
}

final class Voce: ObservableObject {
    private let sintetizzatore = AVSpeechSynthesizer()

    func dici(_ testo: String) {
        sintetizzatore.stopSpeaking(at: .immediate)
        let frase = AVSpeechUtterance(string: testo)
        frase.voice = AVSpeechSynthesisVoice(language: "it-IT")
        frase.rate = AVSpeechUtteranceDefaultSpeechRate * 0.92
        sintetizzatore.speak(frase)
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

    private let combinazioni = [
        Combinazione(nome: "Centro", descrizione: "La carta in mezzo alla cartella"),
        Combinazione(nome: "Poker", descrizione: "Le prime 4 carte della prima riga, stesso valore"),
        Combinazione(nome: "Angolo", descrizione: "Le 4 carte ai vertici della cartella"),
        Combinazione(nome: "Rombo", descrizione: "Le 4 carte intorno al centro"),
        Combinazione(nome: "Sinco", descrizione: "5 carte di fila: un lato o una diagonale")
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(spacing: 2) {
                    Text("SINCO")
                        .font(.system(size: 38, weight: .bold))
                        .foregroundColor(Color(red: 0.98, green: 0.91, blue: 0.62))
                    Text("Il gioco delle 5 combinazioni")
                        .foregroundColor(.white)
                }

                Picker("Mazzo", selection: $mazzoScelto) {
                    Text("Napoletane").tag("Napoletane")
                    Text("Piacentine").tag("Piacentine")
                }
                .pickerStyle(.segmented)
                .padding(4)
                .background(Color.white.opacity(0.92))
                .cornerRadius(10)

                CartaView(carta: estratte.last, mazzoScelto: mazzoScelto)

                Text(estratte.last?.nome ?? "Pronto")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)

                Text("Estratte \(estratte.count) su 40 · rimaste \(mazzo.count)")
                    .foregroundColor(.white.opacity(0.85))

                Button(action: estrai) {
                    Text(mazzo.isEmpty ? "MAZZO FINITO" : "ESTRAI CARTA")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                }
                .background(mazzo.isEmpty ? Color.gray : Color(red: 0.66, green: 0.20, blue: 0.15))
                .foregroundColor(.white)
                .cornerRadius(14)
                .disabled(mazzo.isEmpty)

                HStack(spacing: 10) {
                    Button("Ripeti") {
                        if let ultima = estratte.last { voce.dici(ultima.nome) }
                    }
                    Button("Annulla ultima", action: annullaUltima)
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
                    .padding(12)
                    .background(Color.white.opacity(0.12))
                    .cornerRadius(12)

                tabellone
                cronologia
                premi
            }
            .padding()
        }
        .background(Color(red: 0.09, green: 0.25, blue: 0.17).ignoresSafeArea())
        .confirmationDialog("Rimescolare tutto e ricominciare?",
                            isPresented: $mostraConferma,
                            titleVisibility: .visible) {
            Button("Nuova partita", role: .destructive) { nuovaPartita() }
            Button("Annulla", role: .cancel) { }
        }
    }

    private var tabellone: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("TABELLONE · carte uscite")
                .font(.headline)
                .foregroundColor(.primary)

            ForEach(Seme.allCases) { seme in
                HStack(spacing: 1) {
                    Text(seme.rawValue)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(seme.colore)
                        .frame(width: 54, alignment: .leading)

                    ForEach(1...10, id: \.self) { valore in
                        let uscita = estratte.contains { $0.valore == valore && $0.seme == seme }
                        let ultima = estratte.last?.valore == valore && estratte.last?.seme == seme
                        Text(Carta(valore: valore, seme: seme).sigla)
                            .font(.system(size: 12, weight: .bold))
                            .frame(width: 25, height: 30)
                            .background(ultima ? Color.red.opacity(0.55) : (uscita ? seme.colore : Color.white))
                            .foregroundColor(uscita ? Color.white : Color.gray)
                            .cornerRadius(4)
                    }
                }
            }
        }
        .padding(12)
        .background(Color(red: 1.0, green: 0.97, blue: 0.91))
        .cornerRadius(14)
    }

    private var cronologia: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("CRONOLOGIA")
                .font(.headline)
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

    private var premi: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("LE 5 COMBINAZIONI · premi assegnati")
                .font(.headline)

            ForEach(combinazioni) { combinazione in
                HStack(alignment: .top, spacing: 10) {
                    Button {
                        if premiAssegnati.contains(combinazione.nome) {
                            premiAssegnati.remove(combinazione.nome)
                        } else {
                            premiAssegnati.insert(combinazione.nome)
                        }
                    } label: {
                        Image(systemName: premiAssegnati.contains(combinazione.nome) ? "checkmark.square.fill" : "square")
                            .font(.title3)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(combinazione.nome).font(.headline)
                        Text(combinazione.descrizione)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(red: 1.0, green: 0.97, blue: 0.91))
        .cornerRadius(14)
    }

    private func estrai() {
        guard let carta = mazzo.popLast() else { return }
        estratte.append(carta)
        if voceAttiva { voce.dici(carta.nome) }
    }

    private func annullaUltima() {
        guard let carta = estratte.popLast() else { return }
        mazzo.append(carta)
    }

    private func nuovaPartita() {
        mazzo = Carta.mazzoCompleto().shuffled()
        estratte = []
        premiAssegnati = []
    }
}

struct CartaView: View {
    let carta: Carta?
    let mazzoScelto: String

    private var coloreBordo: Color {
        mazzoScelto == "Napoletane"
            ? Color(red: 0.66, green: 0.20, blue: 0.15)
            : Color(red: 0.10, green: 0.32, blue: 0.46)
    }

    private var coloreRetro: Color {
        mazzoScelto == "Napoletane"
            ? Color(red: 0.57, green: 0.17, blue: 0.13)
            : Color(red: 0.10, green: 0.32, blue: 0.46)
    }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 22)
                .fill(carta == nil ? coloreRetro : Color.white)
            RoundedRectangle(cornerRadius: 22)
                .stroke(coloreBordo, lineWidth: 4)

            if let carta = carta {
                faccia(carta)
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
        .frame(width: 260, height: 380)
        .shadow(radius: 8)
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
