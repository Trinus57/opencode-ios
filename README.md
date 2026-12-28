# OpenCode iOS (arayüz kopyası)

OpenCode masaüstü arayüzünün SwiftUI ile iOS için bire bir düzen kopyası.
Minimum iOS 18.0 (iPhone iOS 18.6.2 ile uyumlu).

## Derleme

GitHub Actions (macos-15) ile imzasız IPA üretilir:
`xcodegen generate` + `xcodebuild ... CODE_SIGNING_ALLOWED=NO`

IPA'yı indirip iloader / AltStore ile ücretsiz Apple ID ile imzalayıp kurabilirsin.

## Web API + Web Arayüzü

Uygulama OpenCode sunucusunun `/api/*` uçlarını kullanır (oturum listesi, mesaj gönderme) ve içinde sunucunun web arayüzünü WebView ile açabilir.

PC tarafında (telefon aynı Wi-Fi'da olmalı):

```bash
OPENCODE_SERVER_PASSWORD=<parola> opencode serve --hostname 0.0.0.0 --port 4096
```

Uygulama içindeki ayarlardan sunucu adresini, kullanıcı adını (`opencode`) ve parolayı gir. Bağlantı yoksa uygulama demo modunda çalışır.
