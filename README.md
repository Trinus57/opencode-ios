# OpenCode iOS (arayüz kopyası)

OpenCode masaüstü arayüzünün SwiftUI ile iOS için bire bir düzen kopyası.
Minimum iOS 18.0 (iPhone iOS 18.6.2 ile uyumlu).

## Derleme

GitHub Actions (macos-15) ile imzasız IPA üretilir:
`xcodegen generate` + `xcodebuild ... CODE_SIGNING_ALLOWED=NO`

IPA'yı indirip iloader / AltStore ile ücretsiz Apple ID ile imzalayıp kurabilirsin.

## Not

Bu bir arayüz demosudur; gerçek model yanıtları üretmez, mesajlar yerel demo yanıtlarıyla cevaplanır.
