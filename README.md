<p align="center"><img src="Assets/AppIcon.png" width="112" alt="Ícone do Mac KeepAlive"></p>

# Mac KeepAlive

Mantenha o Mac acordado enquanto uma tarefa termina. Uma xícara na barra de menus mostra o estado da sessão. O app funciona offline e não ocupa espaço no Dock.

O painel aparece na primeira abertura. Se o ícone ficar escondido, abra o app de novo pelo Finder ou Spotlight. Fechar a janela mantém o app ativo na barra.

## Como usar

- **Clique** para abrir o painel e ligar ou desligar a sessão.
- **Clique secundário** para alternar diretamente, sem abrir o painel.
- **Duração** oferece 15 ou 30 minutos, 1, 2 ou 4 horas e a opção sem limite. Uma nova duração reinicia a contagem. Ajustar a hora do Mac só muda o horário de término exibido.
- **Manter a tela ligada** evita que a tela apague por inatividade. Esse ajuste pode mudar sem reiniciar o prazo.
- **Abrir ao iniciar sessão** é opcional. A última duração e o ajuste da tela ficam salvos. O Mac KeepAlive sempre abre com a sessão desligada.

A xícara preenchida indica um pedido ativo deste app. Você pode encerrá-lo a qualquer momento ou sair do aplicativo para liberar seus pedidos de energia.

### Já tenho um caffeinate rodando

Pedidos ativos de `/usr/bin/caffeinate` identificados na sua conta aparecem em uma seção separada. Confira o PID e o horário. Para parar apenas aquele pedido, use **Encerrar…** e confirme. Não faça isso durante uma tarefa que ainda depende do bloqueio. Se quiser continuar pelo app, ligue primeiro a sessão desejada e só depois encerre o processo antigo.

A confirmação verifica novamente o caminho do executável, a conta, o PID, a hora de criação e a existência de uma solicitação ativa. Se a identidade mudar, a ação é recusada. Quando o app detecta um pedido sem conseguir confirmar a identidade do processo, mostra um aviso e mantém a opção de encerrar indisponível para ele.

O macOS continua responsável pelo repouso manual, bloqueio de segurança e comportamento da tampa. Outros aplicativos e os ajustes globais podem manter o Mac acordado mesmo com esta sessão desligada.

## Compilar e instalar

Requisitos de execução: macOS 14 ou posterior. Para compilar, use uma versão do Xcode com Swift 5.9 ou posterior e o SDK do macOS.

```sh
swift test
bash scripts/build.sh
open out
```

Mova **Mac KeepAlive.app** para Aplicativos no Finder e abra-o. A compilação produz um app local com assinatura ad hoc, sem notarização da Apple. Em outro computador, prefira compilar o código-fonte localmente.

## Verificação

A suíte verifica prazos, erros de configuração, liberação de recursos, identidade de processos e integração real com o IOKit. O teste de integração do caffeinate usa um processo temporário próprio com prazo de seis segundos.

Para verificar manualmente, rode `pmset -g assertions` antes, durante e após uma sessão. As linhas do Mac KeepAlive aparecem enquanto o app mantém o pedido. O restante da lista depende de outras atividades no computador.

[Proposta e referências](docs/proposta.md)
