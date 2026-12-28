import SwiftUI
import UIKit

// MARK: - Renkler (OpenCode masaustu arayuzunden orneklendi)
private extension Color {
    static let ocBG = Color(red: 0.043, green: 0.043, blue: 0.043)          // #0B0B0B
    static let ocCard = Color(red: 0.086, green: 0.086, blue: 0.086)        // #161616
    static let ocBubble = Color(red: 0.169, green: 0.169, blue: 0.169)      // #2B2B2B
    static let ocComposer = Color(red: 0.122, green: 0.122, blue: 0.122)    // #1F1F1F
    static let ocBorder = Color(red: 0.145, green: 0.145, blue: 0.145)      // #252525
    static let ocText = Color(red: 0.929, green: 0.929, blue: 0.929)        // #EDEDED
    static let ocSecondary = Color(red: 0.604, green: 0.604, blue: 0.604)   // #9A9A9A
    static let ocPill = Color(red: 0.102, green: 0.102, blue: 0.102)        // #1A1A1A
    static let ocPillActive = Color(red: 0.18, green: 0.18, blue: 0.18)     // #2E2E2E
    static let ocTeal = Color(red: 0.392, green: 0.847, blue: 0.796)        // #64D8CB
}

// MARK: - Modeller
private enum MessageKind {
    case user(String)
    case assistant(String)
    case thought(String)
    case tool(String, Int)
}

private struct ChatMessage: Identifiable {
    let id = UUID()
    let kind: MessageKind
}

private struct Session: Identifiable {
    let id = UUID()
    var remoteID: String? = nil
    var title: String
    var usage: String
    var messages: [ChatMessage]
}

private func md(_ s: String) -> AttributedString {
    (try? AttributedString(markdown: s)) ?? AttributedString(s)
}

private let demoSessions: [Session] = [
    Session(
        title: "Video oluşturma yeteneği",
        usage: "125k",
        messages: [
            .init(kind: .assistant("Elbette, önce ortamı kontrol edip sonra uygulamayı oluşturacağım.")),
            .init(kind: .user("Git hub ile bu opencodenin bir uygulamasını yap arayüz bire bir aynısı olsun birde ios 18.6.2 için")),
            .init(kind: .thought("Arayüzü ekran görüntüsünden çözüyorum: koyu tema, oturum sekmeleri, sağa dayalı kullanıcı balonu ve alttaki bileşen kutusu.")),
            .init(kind: .tool("Çalıştırıldı", 4)),
            .init(kind: .assistant("Arayüz hazır. Bu ekran, OpenCode'un iOS için bire bir düzen kopyasıdır; mesaj gönderirsen demo yanıtı üretir.")),
        ]
    ),
    Session(
        title: "ATK A9 Plus Linux driver",
        usage: "42k",
        messages: [
            .init(kind: .user("ATK A9 Plus Linux driver durumunu kontrol eder misin?")),
            .init(kind: .assistant("Cihaz USB üzerinden algılanıyor. Sürücü durumu için `lsusb` çıktısını inceleyebiliriz.")),
        ]
    ),
    Session(
        title: "Merhaba",
        usage: "8k",
        messages: [
            .init(kind: .assistant("Merhaba! Size nasıl yardımcı olabilirim?")),
        ]
    ),
]

// MARK: - Ana gorunum
struct ContentView: View {
    @State private var sessions: [Session] = demoSessions
    @State private var activeID: UUID = demoSessions[0].id
    @State private var draft: String = ""
    @State private var showSidebar = false
    @State private var replyTask: Task<Void, Never>?
    @State private var serverURL: String = UserDefaults.standard.string(forKey: "oc_server_url") ?? "http://192.168.1.105:4096"
    @State private var serverUser: String = UserDefaults.standard.string(forKey: "oc_server_user") ?? "opencode"
    @State private var serverPass: String = UserDefaults.standard.string(forKey: "oc_server_pass") ?? ""
    @State private var connected = false
    @State private var showSettings = false
    @State private var showWeb = false

    private var config: ServerConfig {
        ServerConfig(baseURL: serverURL, username: serverUser, password: serverPass)
    }

    private var active: Session {
        sessions.first(where: { $0.id == activeID }) ?? sessions[0]
    }
    private var isGenerating: Bool { replyTask != nil }

    var body: some View {
        ZStack(alignment: .leading) {
            Color.ocBG.ignoresSafeArea()

            VStack(spacing: 0) {
                titleBar
                toolbarRow
                mainCard
            }

            if showSidebar {
                Color.black.opacity(0.55)
                    .ignoresSafeArea()
                    .onTapGesture { withAnimation(.easeOut(duration: 0.2)) { showSidebar = false } }
                sidebar
                    .transition(.move(edge: .leading))
            }
        }
        .preferredColorScheme(.dark)
        .task { await connect() }
        .sheet(isPresented: $showSettings) {
            SettingsView(serverURL: $serverURL, serverUser: $serverUser, serverPass: $serverPass) {
                saveConfig()
                Task { await connect() }
            }
        }
        .sheet(isPresented: $showWeb) {
            WebInterfaceView(config: config)
        }
    }

    // MARK: Ust cubuklar
    private var titleBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "sidebar.left")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Color.ocText)
            Circle().fill(Color.ocTeal).frame(width: 11, height: 11)
            Spacer()
            Text("OpenCode")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color.ocText)
            Spacer()
            HStack(spacing: 9) {
                Circle().fill(Color(red: 1.0, green: 0.62, blue: 0.04)).frame(width: 11, height: 11)
                Circle().fill(Color(red: 0.196, green: 0.843, blue: 0.294)).frame(width: 11, height: 11)
                Circle().fill(Color(red: 1.0, green: 0.271, blue: 0.227)).frame(width: 11, height: 11)
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 42)
    }

    private var toolbarRow: some View {
        HStack(spacing: 18) {
            Button { withAnimation(.easeOut(duration: 0.2)) { showSidebar.toggle() } } label: {
                Image(systemName: "line.3.horizontal").font(.system(size: 14, weight: .medium))
            }
            Image(systemName: "rectangle.leftthird.inset.filled")
                .font(.system(size: 13))
            Image(systemName: "magnifyingglass")
                .font(.system(size: 13, weight: .medium))
            Image(systemName: "clock.arrow.circlepath")
                .font(.system(size: 13))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(sessions) { s in
                        sessionPill(s)
                    }
                }
            }
            Button { newSession() } label: {
                Image(systemName: "plus").font(.system(size: 15, weight: .medium))
            }
        }
        .foregroundStyle(Color.ocSecondary)
        .padding(.horizontal, 16)
        .frame(height: 40)
    }

    private func sessionPill(_ s: Session) -> some View {
        let isActive = s.id == activeID
        return Button {
            selectSession(s)
        } label: {
            HStack(spacing: 6) {
                Text("T")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(isActive ? Color.ocText : Color.ocSecondary)
                    .frame(width: 16, height: 16)
                    .background(RoundedRectangle(cornerRadius: 4).fill(Color.ocBubble))
                Text(s.title)
                    .font(.system(size: 13, weight: isActive ? .medium : .regular))
                    .lineLimit(1)
                if isActive {
                    Image(systemName: "square.grid.2x2")
                        .font(.system(size: 10))
                }
            }
            .foregroundStyle(isActive ? Color.ocText : Color.ocSecondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 8).fill(isActive ? Color.ocPillActive : Color.ocPill))
        }
        .buttonStyle(.plain)
    }

    // MARK: Ana kart
    private var mainCard: some View {
        VStack(spacing: 0) {
            sessionHeader
            messagesScroll
            composer
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.ocCard))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.ocBorder, lineWidth: 1))
        .padding(.horizontal, 8)
        .padding(.bottom, 8)
        .padding(.top, 2)
    }

    private var sessionHeader: some View {
        HStack(spacing: 7) {
            Text("T")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(Color.ocText)
                .frame(width: 18, height: 18)
                .background(RoundedRectangle(cornerRadius: 5).fill(Color.ocBubble))
            Text("Test")
                .font(.system(size: 13))
                .foregroundStyle(Color.ocSecondary)
            Text("/")
                .font(.system(size: 13))
                .foregroundStyle(Color(red: 0.35, green: 0.35, blue: 0.35))
            Text(active.title)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Color.ocText)
                .lineLimit(1)
            Image(systemName: "ellipsis")
                .font(.system(size: 12))
                .foregroundStyle(Color.ocSecondary)
            Spacer()
            Circle()
                .fill(connected ? Color.green : Color.orange)
                .frame(width: 7, height: 7)
            Image(systemName: "arrow.counterclockwise.circle")
                .font(.system(size: 14))
                .foregroundStyle(Color.ocSecondary)
            Text(active.usage)
                .font(.system(size: 12))
                .foregroundStyle(Color.ocSecondary)
            Image(systemName: "square.on.square")
                .font(.system(size: 12))
                .foregroundStyle(Color.ocSecondary)
            Image(systemName: "sidebar.right")
                .font(.system(size: 13))
                .foregroundStyle(Color.ocSecondary)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
    }

    // MARK: Mesajlar
    private var messagesScroll: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 20) {
                    ForEach(active.messages) { msg in
                        messageRow(msg)
                            .id(msg.id)
                    }
                    Color.clear.frame(height: 4).id("bottom")
                }
                .padding(.horizontal, 22)
                .padding(.top, 10)
                .padding(.bottom, 16)
            }
            .onChange(of: active.messages.count) { _, _ in
                withAnimation(.easeOut(duration: 0.25)) { proxy.scrollTo("bottom", anchor: .bottom) }
            }
            .onAppear { proxy.scrollTo("bottom", anchor: .bottom) }
        }
    }

    @ViewBuilder
    private func messageRow(_ msg: ChatMessage) -> some View {
        switch msg.kind {
        case .user(let text):
            HStack {
                Spacer(minLength: 48)
                Text(text)
                    .font(.system(size: 15))
                    .foregroundStyle(Color.ocText)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Color.ocBubble))
            }
        case .assistant(let text):
            VStack(alignment: .leading, spacing: 8) {
                Text(md(text))
                    .font(.system(size: 16))
                    .foregroundStyle(Color.ocText)
                    .lineSpacing(6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button {
                    UIPasteboard.general.string = text
                } label: {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 12))
                        .foregroundStyle(Color.ocSecondary)
                }
                .buttonStyle(.plain)
            }
        case .thought(let text):
            VStack(alignment: .leading, spacing: 7) {
                Text("Düşünce")
                    .font(.system(size: 13))
                    .foregroundStyle(Color.ocSecondary)
                Text(text)
                    .font(.system(size: 15))
                    .foregroundStyle(Color.ocText.opacity(0.85))
                    .lineSpacing(5)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        case .tool(let label, let count):
            HStack(spacing: 6) {
                Text(label)
                    .font(.system(size: 13))
                    .foregroundStyle(Color.ocSecondary)
                Text("\(count) komut")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.ocText)
            }
        }
    }

    // MARK: Bilesen kutusu (composer)
    private var composer: some View {
        VStack(spacing: 10) {
            TextField(
                "",
                text: $draft,
                prompt: Text("Takip iletisi ekleyin; komutlar için /, bağlam için @...")
                    .foregroundStyle(Color.ocSecondary),
                axis: .vertical
            )
            .font(.system(size: 16))
            .foregroundStyle(Color.ocText)
            .tint(Color.ocText)
            .lineLimit(1...4)
            .submitLabel(.send)
            .onSubmit(send)

            HStack(spacing: 14) {
                Button { /* ekle */ } label: {
                    Image(systemName: "plus").font(.system(size: 16, weight: .medium))
                }
                HStack(spacing: 4) {
                    Text("Build").font(.system(size: 13, weight: .medium))
                    Image(systemName: "chevron.down").font(.system(size: 9, weight: .semibold))
                }
                Rectangle().fill(Color.ocBorder).frame(width: 1, height: 16)
                HStack(spacing: 4) {
                    Text("OpenCode API").foregroundStyle(Color.ocSecondary)
                    Text("/").foregroundStyle(Color(red: 0.35, green: 0.35, blue: 0.35))
                    Text("Muse Ember 1.1 Free").foregroundStyle(Color.ocText.opacity(0.8))
                    Text("Medium").foregroundStyle(Color.ocSecondary)
                    Image(systemName: "chevron.down").font(.system(size: 9, weight: .semibold))
                }
                .font(.system(size: 13))
                Spacer()
                Image(systemName: "mic")
                    .font(.system(size: 14))
                    .foregroundStyle(Color.ocSecondary)
                Button(action: isGenerating ? stop : send) {
                    Image(systemName: isGenerating ? "square.fill" : "arrow.up")
                        .font(.system(size: isGenerating ? 11 : 13, weight: .bold))
                        .foregroundStyle(.black)
                        .frame(width: 30, height: 30)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Color.white))
                }
                .buttonStyle(.plain)
                .disabled(!isGenerating && draft.trimmingCharacters(in: .whitespaces).isEmpty)
                .opacity(isGenerating || !draft.isEmpty ? 1 : 0.45)
            }
            .foregroundStyle(Color.ocText)
        }
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, 12)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color.ocComposer))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.ocBorder, lineWidth: 1))
        .padding(.horizontal, 14)
        .padding(.bottom, 14)
    }

    // MARK: Kenar cubugu
    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Text("T")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Color.ocText)
                    .frame(width: 20, height: 20)
                    .background(RoundedRectangle(cornerRadius: 5).fill(Color.ocBubble))
                Text("OpenCode")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.ocText)
                Spacer()
            }
            Button { newSession() } label: {
                HStack(spacing: 8) {
                    Image(systemName: "plus").font(.system(size: 13, weight: .medium))
                    Text("Yeni oturum").font(.system(size: 14))
                    Spacer()
                }
                .foregroundStyle(Color.ocText)
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.ocBubble))
            }
            .buttonStyle(.plain)

            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").font(.system(size: 12))
                Text("Oturum ara...").font(.system(size: 13))
                Spacer()
            }
            .foregroundStyle(Color.ocSecondary)
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.ocPill))

            Button { showWeb = true } label: {
                HStack(spacing: 8) {
                    Image(systemName: "globe").font(.system(size: 13, weight: .medium))
                    Text("Web Arayüzü").font(.system(size: 14))
                    Spacer()
                    Circle().fill(connected ? Color.green : Color.orange).frame(width: 7, height: 7)
                }
                .foregroundStyle(Color.ocText)
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.ocPill))
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 4) {
                Text("OTURUMLAR")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Color.ocSecondary)
                    .padding(.bottom, 2)
                ForEach(sessions) { s in
                    Button {
                        selectSession(s)
                        withAnimation(.easeOut(duration: 0.2)) { showSidebar = false }
                    } label: {
                        HStack(spacing: 8) {
                            Text("T")
                                .font(.system(size: 10, weight: .bold))
                                .frame(width: 18, height: 18)
                                .background(RoundedRectangle(cornerRadius: 4).fill(Color.ocBubble))
                            Text(s.title)
                                .font(.system(size: 14, weight: s.id == activeID ? .medium : .regular))
                                .lineLimit(1)
                            Spacer()
                            Text(s.usage)
                                .font(.system(size: 11))
                                .foregroundStyle(Color.ocSecondary)
                        }
                        .foregroundStyle(s.id == activeID ? Color.ocText : Color.ocSecondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 8).fill(s.id == activeID ? Color.ocPillActive : Color.clear))
                    }
                    .buttonStyle(.plain)
                }
            }
            Spacer()
            HStack(spacing: 10) {
                Image(systemName: "person.crop.circle.fill")
                    .font(.system(size: 18))
                    .foregroundStyle(Color.ocSecondary)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Hesap").font(.system(size: 13, weight: .medium)).foregroundStyle(Color.ocText)
                    Text("OpenCode API").font(.system(size: 11)).foregroundStyle(Color.ocSecondary)
                }
                Spacer()
                Button { showSettings = true } label: {
                    Image(systemName: "gearshape").font(.system(size: 14)).foregroundStyle(Color.ocSecondary)
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 10)
        }
        .padding(18)
        .frame(width: 284)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(Color(red: 0.067, green: 0.067, blue: 0.067))
        .overlay(Rectangle().fill(Color.ocBorder).frame(width: 1), alignment: .trailing)
    }

    // MARK: Eylemler
    private func saveConfig() {
        UserDefaults.standard.set(serverURL, forKey: "oc_server_url")
        UserDefaults.standard.set(serverUser, forKey: "oc_server_user")
        UserDefaults.standard.set(serverPass, forKey: "oc_server_pass")
    }

    private func connect() async {
        guard config.isValid else { return }
        let api = OpenCodeAPI(config: config)
        do {
            let remote = try await api.listSessions()
            guard !remote.isEmpty else { connected = true; return }
            await MainActor.run {
                connected = true
                sessions = remote.map { r in
                    Session(remoteID: r.id, title: r.title ?? "Oturum", usage: "·", messages: [])
                }
                if let first = sessions.first { activeID = first.id }
            }
            await loadRemoteMessages()
        } catch {
            await MainActor.run { connected = false }
        }
    }

    private func selectSession(_ s: Session) {
        activeID = s.id
        Task { await loadRemoteMessages() }
    }

    private func loadRemoteMessages() async {
        guard connected, let remoteID = active.remoteID else { return }
        let api = OpenCodeAPI(config: config)
        guard let msgs = try? await api.listMessages(sessionID: remoteID) else { return }
        let mapped = msgs.flatMap { $0.toChatMessages() }.compactMap { raw -> ChatMessage? in
            let parts = raw.split(separator: "\t", maxSplits: 1).map(String.init)
            guard parts.count == 2 else { return nil }
            switch parts[0] {
            case "user": return ChatMessage(kind: .user(parts[1]))
            case "thought": return ChatMessage(kind: .thought(parts[1]))
            case "tool": return ChatMessage(kind: .tool("Çalıştırıldı", Int(parts[1]) ?? 0))
            default: return ChatMessage(kind: .assistant(parts[1]))
            }
        }
        await MainActor.run {
            guard let i = sessions.firstIndex(where: { $0.id == activeID }) else { return }
            sessions[i].messages = mapped
        }
    }

    private func newSession() {
        withAnimation(.easeOut(duration: 0.2)) { showSidebar = false }
        let local = Session(
            title: "Yeni oturum",
            usage: "0",
            messages: [.init(kind: .assistant("Yeni oturum açıldı. Nasıl yardımcı olabilirim?"))]
        )
        sessions.insert(local, at: 0)
        activeID = local.id
        guard connected else { return }
        let api = OpenCodeAPI(config: config)
        let localID = local.id
        Task {
            if let remote = try? await api.createSession() {
                await MainActor.run {
                    if let i = sessions.firstIndex(where: { $0.id == localID }) {
                        sessions[i].remoteID = remote.id
                        sessions[i].title = remote.title ?? "Yeni oturum"
                    }
                }
            }
        }
    }

    private func append(_ kind: MessageKind) {
        guard let i = sessions.firstIndex(where: { $0.id == activeID }) else { return }
        sessions[i].messages.append(ChatMessage(kind: kind))
    }

    private func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isGenerating else { return }
        draft = ""
        append(.user(text))
        let sessionID = activeID

        // Bagliysa gercek API'ye gonder
        if connected, let remoteID = active.remoteID {
            let api = OpenCodeAPI(config: config)
            replyTask = Task { @MainActor in
                do {
                    let reply = try await api.sendMessage(sessionID: remoteID, text: text)
                    guard !Task.isCancelled else { replyTask = nil; return }
                    let mapped = reply.toChatMessages()
                    if let i = sessions.firstIndex(where: { $0.id == sessionID }) {
                        for raw in mapped {
                            let parts = raw.split(separator: "\t", maxSplits: 1).map(String.init)
                            guard parts.count == 2 else { continue }
                            switch parts[0] {
                            case "thought": sessions[i].messages.append(ChatMessage(kind: .thought(parts[1])))
                            case "tool": sessions[i].messages.append(ChatMessage(kind: .tool("Çalıştırıldı", Int(parts[1]) ?? 0)))
                            case "user": sessions[i].messages.append(ChatMessage(kind: .user(parts[1])))
                            default: sessions[i].messages.append(ChatMessage(kind: .assistant(parts[1])))
                            }
                        }
                        if mapped.isEmpty {
                            sessions[i].messages.append(ChatMessage(kind: .assistant("(Sunucu boş yanıt döndü)")))
                        }
                    }
                } catch {
                    if let i = sessions.firstIndex(where: { $0.id == sessionID }) {
                        sessions[i].messages.append(ChatMessage(kind: .assistant("Bağlantı hatası: \(error.localizedDescription). Ayarlardan sunucu adresini ve parolasını kontrol edin.")))
                    }
                }
                replyTask = nil
            }
            return
        }

        replyTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(800))
            guard !Task.isCancelled else { replyTask = nil; return }
            if let i = sessions.firstIndex(where: { $0.id == sessionID }) {
                sessions[i].messages.append(ChatMessage(kind: .thought("İsteği inceliyorum: \"\(text)\"")))
            }
            try? await Task.sleep(for: .milliseconds(900))
            guard !Task.isCancelled else { replyTask = nil; return }
            if let i = sessions.firstIndex(where: { $0.id == sessionID }) {
                sessions[i].messages.append(ChatMessage(kind: .tool("Çalıştırıldı", 1)))
            }
            try? await Task.sleep(for: .milliseconds(700))
            guard !Task.isCancelled else { replyTask = nil; return }
            if let i = sessions.firstIndex(where: { $0.id == sessionID }) {
                sessions[i].messages.append(ChatMessage(kind: .assistant("Bu, OpenCode arayüzünün iOS kopyasıdır. Mesajlaştıkça yerel demo yanıtları üretilir; gerçek model bağlantısı için `opencode serve` ucuna bağlanabilir.")))
            }
            replyTask = nil
        }
    }

    private func stop() {
        replyTask?.cancel()
        replyTask = nil
    }
}

// MARK: - Sunucu ayarlari
private struct SettingsView: View {
    @Binding var serverURL: String
    @Binding var serverUser: String
    @Binding var serverPass: String
    var onSave: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("OpenCode Sunucusu") {
                    TextField("Sunucu adresi", text: $serverURL)
                        .autocapitalization(.none)
                        .keyboardType(.URL)
                    TextField("Kullanıcı adı", text: $serverUser)
                        .autocapitalization(.none)
                }
                Section("Kimlik Doğrulama") {
                    SecureField("Parola (OPENCODE_SERVER_PASSWORD)", text: $serverPass)
                }
                Section {
                    Text("PC'de `opencode serve --hostname 0.0.0.0 --port 4096` çalışıyor ve telefon aynı Wi-Fi'da olmalı. Adres örnek: http://192.168.1.105:4096")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Sunucu Ayarları")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Vazgeç") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kaydet") {
                        onSave()
                        dismiss()
                    }
                    .bold()
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}
