# Alchemy 2.0 — Python

Autor: Igor Pieper. Druga generacja gry, oparta na Pythonie i Arcade. Zawiera 53 elementy i 72 receptury.

## Uruchamianie wydania Windows

Rozpakuj ZIP i uruchom **Alchemy-2.0.exe**. Python ani dodatkowe biblioteki nie są potrzebne. Nie uruchamiaj pliku bezpośrednio wewnątrz ZIP.

## Sterowanie

- Przeciągnij element na drugi i puść, aby je połączyć.
- Catalog otwiera odkryte elementy. Kliknięcie grafiki pobiera element na planszę; kółko myszy przewija katalog.
- Clear czyści planszę. Wyrzucenie elementu na prawy panel usuwa go z planszy.
- Trzykrotne kliknięcie elementu tworzy kopię. Trzykrotne kliknięcie pustego miejsca przywraca żywioły startowe.
- Esc wraca z katalogu, a na planszy zamyka grę. Podwójne kliknięcie przycisku zasilania również zamyka grę.

Odkrycia są zapisywane lokalnie w `%LOCALAPPDATA%/Alchemy/2.0`. Ta wersja ma oddzielny postęp od wersji Godot.

## Źródła

Katalog **Source** zawiera kod i grafiki. Dla źródeł: Python 3.11, `pip install -r requirements.txt`, następnie `python main.py`. Źródła można uruchomić z dowolnego katalogu roboczego.

Test wersji źródłowej: `python tests/test_release.py`. Test spakowanego programu: `Alchemy-2.0.exe --smoke-test`.

## Poprawki do wydania

Naprawiono przeciąganie i kończenie chwytu, pobieranie z katalogu, przewijanie, odczyt zasobów z dowolnej ścieżki oraz zapisywanie odkryć. Wyłączono domyślne odkrycie wszystkich elementów. Długie nazwy zawijają się. Oryginalne 72 receptury zachowano bez zmian.

PNG skompresowano bezstratnie. Niepotrzebne warianty tła pominięto w paczce; ich oryginały pozostają w archiwalnym demie.

Licencja gry: LICENSE.txt. Licencje użytych bibliotek: Third-party licenses.

## Wersje projektu

- [1.0 — Scratch](https://github.com/IgorPieper/Alchemy_Game/releases/tag/v1.0)
- [2.0 — Python / Windows](https://github.com/IgorPieper/Alchemy_Game/releases/tag/v2.0)

W archiwum kod jest w katalogu Source; w repozytorium źródła wersji 2.0 są bezpośrednio w katalogu głównym. Godot 3.0 pozostaje w rozwoju i nie jest częścią tych wydań.
