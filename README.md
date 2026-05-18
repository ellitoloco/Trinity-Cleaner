# Trinity Cleaner

Safe Windows cleanup CLI with interactive and automated modes.

Trinity Cleaner is a professional, safety-first cleanup tool for Windows. It runs from Command Prompt or PowerShell, supports dry-run analysis, writes logs, and avoids broad or dangerous paths.

[English](#english) | [Portugues](#portugues)

## GitHub Description

Safe Windows cleanup CLI with interactive menus, automated modes, dry-run analysis, logs, and smart safeguards.

## English

### Overview

Trinity Cleaner helps users remove common temporary files and caches from Windows without turning the terminal into a chaos button.

It was built for public use: simple for beginners, useful for advanced users, and cautious by default.

### Features

- Interactive menu for guided cleanup.
- Command-line modes for automation.
- `DryRun` mode to analyze before deleting anything.
- Execution logs stored in `logs/`.
- Quick cleanup for user temporary files.
- Deep cleanup for common Windows caches.
- Browser cache cleanup for Edge, Chrome, Brave, and Firefox.
- Optional Recycle Bin cleanup.
- DNS cache cleanup.
- Admin-aware behavior: system areas are skipped when the terminal is not elevated.
- Safety checks to avoid deleting broad or dangerous folders.

### Requirements

- Windows 10 or Windows 11.
- PowerShell 5.1 or newer.
- Administrator terminal for the best results in `Deep` mode.

### Quick Start

Open Command Prompt in the project folder and run:

```bat
trinity-cleaner.cmd
```

Run a safe analysis without deleting anything:

```bat
trinity-cleaner.cmd Analyze
```

Simulate a quick cleanup:

```bat
trinity-cleaner.cmd Quick -DryRun
```

Run a quick cleanup without confirmation prompts:

```bat
trinity-cleaner.cmd Quick -Yes
```

Run a deep cleanup:

```bat
trinity-cleaner.cmd Deep
```

For `Deep` mode, open Command Prompt as Administrator to allow system cache cleanup.

### Modes

| Mode | Description |
| --- | --- |
| `Interactive` | Opens the interactive menu. |
| `Analyze` | Simulates deep cleanup, browser cleanup, and Recycle Bin cleanup without deleting files. |
| `Quick` | Cleans user temporary files. |
| `Deep` | Runs quick cleanup plus Windows temp files, update cache, shaders, crash dumps, and thumbnails. |
| `Browsers` | Cleans Edge, Chrome, Brave, and Firefox caches when browsers are closed. |
| `RecycleBin` | Empties the Recycle Bin. |
| `Network` | Runs `ipconfig /flushdns`. |
| `Help` | Shows usage instructions. |

### Flags

| Flag | Description |
| --- | --- |
| `-DryRun` | Simulates cleanup and shows potential space savings. |
| `-Yes` | Runs without confirmation prompts. Useful for automation. |
| `-NoColor` | Disables colored output. Useful for external logs. |
| `-LogPath` | Sets a custom log file path. |

### Safety Notes

Trinity Cleaner avoids broad or dangerous paths such as the drive root, the user profile root, `Windows`, `Program Files`, full `AppData`, and full `ProgramData`.

Still, automated cleanup deserves respect. Run `Analyze` or use `-DryRun` first, review the output, and then run the real cleanup. Think of it as checking the dungeon map before fighting the final boss.

### Project Structure

```text
Trinity Cleaner/
|-- TrinityCleaner.ps1
|-- trinity-cleaner.cmd
|-- README.md
|-- LICENSE
`-- .gitignore
```

### Publishing to GitHub

```bat
git init
git branch -M main
git add .
git commit -m "Initial release of Trinity Cleaner"
git remote add origin https://github.com/YOUR_USERNAME/Trinity-Cleaner.git
git push -u origin main
```

### Roadmap

- JSON reports for integrations.
- Optional installer to add the command to `PATH`.
- Automated tests for safety checks.
- Custom cleanup presets through a configuration file.

### License

This project is licensed under the MIT License. See [LICENSE](LICENSE).

## Portugues

### Visao geral

Trinity Cleaner e uma ferramenta de limpeza segura para Windows, feita para rodar pelo Prompt de Comando ou PowerShell.

Ela ajuda a remover arquivos temporarios e caches comuns sem transformar o terminal em um botao de caos. A ideia e ser simples para iniciantes, util para usuarios avancados e cautelosa por padrao.

### Recursos

- Menu interativo para limpeza guiada.
- Modos por linha de comando para automacao.
- Modo `DryRun` para analisar antes de apagar qualquer coisa.
- Logs de execucao salvos em `logs/`.
- Limpeza rapida de arquivos temporarios do usuario.
- Limpeza profunda de caches comuns do Windows.
- Limpeza de cache dos navegadores Edge, Chrome, Brave e Firefox.
- Esvaziamento opcional da Lixeira.
- Limpeza de cache DNS.
- Comportamento inteligente com permissoes: areas do sistema sao puladas quando o terminal nao esta como Administrador.
- Verificacoes de seguranca para evitar apagar pastas amplas ou perigosas.

### Requisitos

- Windows 10 ou Windows 11.
- PowerShell 5.1 ou superior.
- Terminal como Administrador para melhores resultados no modo `Deep`.

### Como usar

Abra o Prompt de Comando na pasta do projeto e execute:

```bat
trinity-cleaner.cmd
```

Rode uma analise segura, sem apagar nada:

```bat
trinity-cleaner.cmd Analyze
```

Simule uma limpeza rapida:

```bat
trinity-cleaner.cmd Quick -DryRun
```

Execute uma limpeza rapida sem perguntas de confirmacao:

```bat
trinity-cleaner.cmd Quick -Yes
```

Execute uma limpeza profunda:

```bat
trinity-cleaner.cmd Deep
```

Para o modo `Deep`, abra o Prompt como Administrador para permitir a limpeza de caches do sistema.

### Modos

| Modo | Descricao |
| --- | --- |
| `Interactive` | Abre o menu interativo. |
| `Analyze` | Simula limpeza profunda, navegadores e Lixeira sem apagar arquivos. |
| `Quick` | Limpa arquivos temporarios do usuario. |
| `Deep` | Executa a limpeza rapida mais temporarios do Windows, cache de updates, shaders, dumps e miniaturas. |
| `Browsers` | Limpa caches de Edge, Chrome, Brave e Firefox quando os navegadores estao fechados. |
| `RecycleBin` | Esvazia a Lixeira. |
| `Network` | Executa `ipconfig /flushdns`. |
| `Help` | Mostra as instrucoes de uso. |

### Flags

| Flag | Descricao |
| --- | --- |
| `-DryRun` | Simula a limpeza e mostra o potencial de espaco. |
| `-Yes` | Executa sem perguntar confirmacao. Ideal para automacao. |
| `-NoColor` | Remove cores da saida. Bom para logs externos. |
| `-LogPath` | Define um arquivo de log personalizado. |

### Seguranca

O Trinity Cleaner evita caminhos amplos ou perigosos, como a raiz do disco, a pasta raiz do usuario, `Windows`, `Program Files`, `AppData` inteiro e `ProgramData` inteiro.

Mesmo assim, limpeza automatica sempre merece respeito. Use `Analyze` ou `-DryRun` primeiro, veja o resultado e so depois execute pra valer. Pense nisso como olhar o mapa da dungeon antes de entrar no boss final.

### Estrutura do projeto

```text
Trinity Cleaner/
|-- TrinityCleaner.ps1
|-- trinity-cleaner.cmd
|-- README.md
|-- LICENSE
`-- .gitignore
```

### Publicando no GitHub

```bat
git init
git branch -M main
git add .
git commit -m "Initial release of Trinity Cleaner"
git remote add origin https://github.com/SEU_USUARIO/Trinity-Cleaner.git
git push -u origin main
```

### Roadmap

- Relatorios em JSON para integracoes.
- Instalador opcional para adicionar o comando ao `PATH`.
- Testes automatizados para funcoes de seguranca.
- Presets customizados por arquivo de configuracao.

### Licenca

Este projeto usa a licenca MIT. Veja [LICENSE](LICENSE).
