# VPN-приложение для CrackVPN и VPN-X3 (iOS)

Клиент для iPhone и iPad, который работает только с подписками сервисов
**CrackVPN** (`cracknet.ru`) и **VPN-X3** (`wg-x3.ru`).

Основан на [Anywhere](https://github.com/NodePassProject/Anywhere) и
[AnywhereKit](https://github.com/NodePassProject/AnywhereKit) от NodePassProject
и распространяется по лицензии **GPL-3.0** (см. `LICENSE`). Исходное описание
проекта — в `UPSTREAM_README.md`.

## Что изменено

- Добавлять можно только подписки с доменов `cracknet.ru` и `wg-x3.ru`
  (и их поддоменов). Чужие подписки и отдельные ключи отклоняются.
  Список доменов: `Packages/AnywhereKit/Sources/AnywhereCore/Branding/ServiceProvider.swift`.
- HWID для Remnawave отправляется всегда.
- Значок приложения и цвет оформления меняются по сервису подписки
  (`Anywhere/Branding/ProviderBranding.swift`, значки в `Anywhere/Assets.xcassets`).
- В карточке подписки: срок, трафик, кнопки «Продлить» (Telegram-бот) и «Кабинет» (сайт).
- Встроенные покупки Anywhere убраны, все функции открыты.
- AnywhereKit лежит в `Packages/AnywhereKit` и подключён как локальный пакет.

## Сборка на Mac

1. Нужен Xcode последней версии (проект собран под Xcode 27, iOS 18+).
2. Нужен платный аккаунт Apple Developer: без него Network Extension не работает.
3. Откройте `Anywhere.xcodeproj`.
4. Для каждой цели (Anywhere, Anywhere Network Extension, Anywhere Widget)
   во вкладке **Signing & Capabilities** выберите свою команду (Team).
5. Идентификаторы приложения начинаются с `ru.cracknet.vpnapp`. Их можно
   поменять до первой загрузки в App Store Connect.
6. Подключите iPhone и нажмите Run.
