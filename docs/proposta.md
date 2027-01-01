# Proposta · Mac KeepAlive

Uma xícara na barra de menus mostra se o app mantém o Mac acordado. O objetivo é deixar uma tarefa longa terminar sem prender a tela ligada nem exigir o Terminal.

## Uso

- Clique na xícara para escolher duração e tela. Um clique secundário alterna a sessão diretamente.
- A opção padrão impede apenas o repouso automático do computador. A tela pode apagar normalmente. Para uma apresentação, marque “Manter a tela ligada”.
- O ícone preenchido indica uma sessão do app. Ao desligar, o Mac volta a seguir os próprios ajustes e os pedidos de outros aplicativos.
- O app abre desligado, inclusive no início da sessão do macOS. Uma sessão sem prazo termina ao sair.
- Um pedido externo de caffeinate aparece separadamente. Para encerrar um pedido identificado, a interface exige uma decisão explícita e uma nova verificação de identidade.

## Referências e escolha técnica

O [KeepingYouAwake](https://github.com/newmarcel/KeepingYouAwake) e o [Open Caffeine](https://github.com/sapsaldog/open-caffeine) demonstram que um utilitário na barra de menus atende bem a esse uso. Ambos são opções para quem prefere um produto já existente.

Este projeto implementa o fluxo em português, com SwiftUI, AppKit e [IOKit](https://developer.apple.com/documentation/iokit/iopmlib_h). Não incorpora código desses projetos. O macOS gerencia pedidos de energia vinculados ao processo. A saída do aplicativo libera os pedidos mesmo em caso de encerramento inesperado. O agente de início de sessão é opcional.

## Critérios de aceitação

1. Um erro ao trocar de modo preserva a sessão anterior.
2. O prazo não aumenta ao mudar a opção da tela. O fim da sessão libera os pedidos do app.
3. Pedidos externos continuam intactos em qualquer transição normal.
4. O app não altera os temporizadores globais, o bloqueio de segurança ou o comportamento de fechar a tampa.
5. Nenhum servidor, conta ou telemetria é necessário.
