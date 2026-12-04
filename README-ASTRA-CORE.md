# ASTRA CORE — Windows Cloud PC (base de provisionamento)

Este repositório contém a base para criar **uma VM Windows 11 isolada por usuário** usando Dockur Windows, Docker Compose e KVM.

## Requisitos do servidor

- Linux x86-64 com virtualização Intel VT-x/AMD-V e `/dev/kvm` disponível
- Docker Engine + Docker Compose v2
- RAM, CPU e armazenamento suficientes para cada VM
- Tailscale instalado no host para acesso privado à rede
- Um servidor permanente: GitHub Actions não é hospedagem de Windows/KVM e não mantém VMs ligadas continuamente

## Criar uma instância

No servidor Linux, clone o repositório e execute:

```bash
git clone https://github.com/heitorguilherrr3-stack/windows.git
cd windows
chmod +x scripts/provision-user.sh
./scripts/provision-user.sh usuario001
```

O script pergunta usuário e senha do Windows sem exibir a senha, cria uma pasta e um disco independentes em `instances/<id>/storage`, gera um arquivo `.env` com permissão restrita e inicia a VM.

Cada usuário recebe:
- Container Docker próprio
- Disco persistente próprio em `instances/<id>/storage`
- Hostname próprio
- Portas locais próprias para console web e RDP

Para criar outro PC, execute o script com outro ID. Não reutilize a pasta de uma instância para outro usuário.

## Segurança

- Senhas ficam apenas no arquivo local `instances/<id>/.env`, ignorado pelo Git.
- Não coloque senhas, tokens ou chaves Tailscale no repositório.
- As portas são vinculadas a `127.0.0.1`; não abra RDP (3389) diretamente na internet.
- Instale e autentique o Tailscale no host. A publicação de acesso remoto deve ser feita pela tailnet, com ACLs por usuário. Não compartilhe uma chave de autenticação entre clientes.
- Faça backups dos diretórios `instances/<id>/storage`.

## Limitações atuais

Isto é a **base de provisionamento das VMs**, não um serviço completo de SaaS. Ainda faltam o site ASTRA CORE (login, painel, cobrança/limites se necessários), API de gerenciamento, fila, monitoramento, backup automatizado e integração de identidade/ACL do Tailscale por cliente. A capacidade de cinco PCs simultâneos depende dos recursos do servidor; não é garantida pelo Compose.

O Dockur instala o Windows, mas não fornece uma licença/ativação do Windows. O wallpaper e a marca ASTRA CORE ainda precisam ser integrados como etapa de personalização da imagem/instalação; nenhum arquivo de wallpaper foi incluído nesta alteração.


## Personalização automática do Windows

O provisionador monta a pasta `oem` no caminho esperado pelo Dockur e cria `install.bat`. Ao concluir a instalação do Windows, esse script instala o cliente oficial Tailscale. Depois, entre na sua tailnet pelo aplicativo Tailscale dentro do Windows; a autenticação não é automática porque nenhuma chave privada foi gravada no repositório.

Para aplicar o wallpaper original ASTRA CORE automaticamente, coloque o arquivo JPG fornecido pelo projeto em `assets/astra-core-wallpaper.jpg` antes de provisionar uma nova VM. O script copia esse arquivo para a pasta OEM da instância. Se o arquivo não estiver presente, o Windows não recebe um wallpaper substituto.


## Wallpaper e acesso pelo Windows App

O provisionador usa o wallpaper original em `assets/file_000000002898820eb5a32db3d44bab60.png`, que já está nesta branch. O Dockur monta a pasta OEM em `/oem`, copia o conteúdo para `C:\\OEM` e executa `install.bat` no primeiro logon; o script define o wallpaper do usuário.

### Acesso privado via Tailscale + Windows App

Instale e autentique o Tailscale no **host Linux** (não é necessário autenticar uma conta Tailscale dentro de cada Windows convidado). Depois de criar a VM, execute:

```bash
sudo ./scripts/expose-rdp-tailnet.sh <id-do-usuario>
```

O script cria um encaminhamento TCP privado do Tailscale para a porta RDP local da instância e mostra o IP Tailscale e a porta. No Windows App, adicione esse endereço como PC. O dispositivo cliente também precisa estar conectado à mesma tailnet. Não use Tailscale Funnel nem exponha a porta RDP publicamente.

O Windows App usa RDP por TCP; o encaminhamento Tailscale Serve é TCP. Acesso depende de host Linux ligado, Docker/VM em execução, Tailscale autenticado e permissões da tailnet.
