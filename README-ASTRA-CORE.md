# ASTRA CORE — base de Windows Cloud PC

Esta branch prepara VMs Windows 11 separadas usando Dockur Windows, Docker Compose e KVM.

## O que já está no repositório

- Um container e um disco persistente por instância.
- Usuário Windows padrão sugerido: `AstraCore`; senha solicitada durante o provisionamento e guardada apenas no `.env` local da instância.
- Wallpaper original ASTRA CORE em `assets/file_000000002898820eb5a32db3d44bab60.png`.
- Personalização OEM que aplica o wallpaper no primeiro logon.
- RDP e console web vinculados somente a `127.0.0.1`.
- Encaminhamento TCP privado via Tailscale Serve para usar o Windows App.

## Requisitos do host

Linux x86-64 com VT-x/AMD-V, `/dev/kvm`, Docker Engine, Docker Compose v2, `ss` e Tailscale instalado e autenticado. O host precisa ter RAM, CPU e armazenamento para cada VM. GitHub Actions não é hospedagem permanente para Windows/KVM.

## Provisionar uma VM

```bash
git clone -b astra-core/setup https://github.com/heitorguilherrr3-stack/windows.git
cd windows
chmod +x scripts/*.sh
./scripts/provision-user.sh usuario001
```

Pressione Enter para aceitar o usuário sugerido `AstraCore`; informe a senha e os recursos da VM. A senha não deve ser adicionada ao Git.

O provisionador copia o wallpaper real do repositório para `instances/<id>/oem/wallpaper.png`, monta essa pasta em `/oem` e o Dockur executa `install.bat` no primeiro logon. O Dockur documenta esse mecanismo de personalização OEM. Consulte o README oficial do Dockur para detalhes.

## Conectar pelo Tailscale + Windows App

Instale e autentique o Tailscale no host Linux:

```bash
sudo tailscale up
```

Depois que a VM estiver criada, publique a porta RDP apenas na tailnet:

```bash
sudo ./scripts/expose-rdp-tailnet.sh usuario001
```

O script mostra o IP Tailscale e a porta. No Windows App, adicione `IP:PORTA` como PC. O dispositivo cliente também precisa estar conectado à mesma tailnet. O encaminhamento é TCP; o RDP pode operar sobre TCP. Não use Funnel e não abra RDP na internet pública.

## Segurança e persistência

- Cada instância tem sua própria pasta `instances/<id>/storage`.
- Credenciais ficam em `instances/<id>/.env` com permissão restrita; não faça commit dessa pasta.
- As portas do host ficam em localhost e só são publicadas na tailnet via Tailscale Serve.
- Faça backup regular dos discos.
- O Windows precisa de licença válida; Dockur não fornece licença.

## O que ainda não está implantado

Este repositório é uma base de provisionamento, não um serviço SaaS já hospedado. Ainda faltam servidor Linux/KVM real, site ASTRA CORE com login/painel, API de provisionamento, fila de cinco usuários, monitoramento, backups automatizados e regras ACL individuais na tailnet. Cinco VMs simultâneas dependem dos recursos do host. Nenhuma VM foi iniciada por este commit, pois não há um host Linux/KVM conectado a esta conversa.
