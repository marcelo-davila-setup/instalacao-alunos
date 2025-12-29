#!/bin/bash

# ===================================================================
# MaceloSetup v1.0 - Setup Completo para Automação de Marketing
# Powered by @marceloagentedigital
# Domain: marceloautomacoes.com.br
# ===================================================================

# Cores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configurações padrão
DOMAIN="marceloautomacoes.com.br"
ADMIN_EMAIL="info@marceloautomacoes.com.br"
INSTALL_MODE="full"

# Subdomínios
EVOLUTION_SUBDOMAIN="api"
TYPEBOT_SUBDOMAIN="bot"
N8N_SUBDOMAIN="n8n"
PORTAINER_SUBDOMAIN="admin"
GRAFANA_SUBDOMAIN="monitor"

# Banner
show_banner() {
    clear
    echo -e "${BLUE}"
    echo "======================================================"
    echo "          MaceloSetup v1.0                           "
    echo "    Setup Completo para Automação de Marketing      "
    echo "                                                     "
    echo "    Powered by @marceloagentedigital                "
    echo "    Domain: marceloautomacoes.com.br                "
    echo "======================================================"
    echo -e "${NC}"
}

# Logging
log() {
    echo -e "${GREEN}[$(date '+%Y-%m-%d %H:%M:%S')] $1${NC}"
}

error() {
    echo -e "${RED}[ERROR] $1${NC}"
    exit 1
}

warning() {
    echo -e "${YELLOW}[WARNING] $1${NC}"
}

# Verificar se é root
check_root() {
    if [[ $EUID -ne 0 ]]; then
        error "Este script deve ser executado como root (use sudo)"
    fi
}

# Verificar sistema operacional
check_system() {
    log "Verificando sistema operacional..."
    
    if [[ -f /etc/os-release ]]; then
        . /etc/os-release
        OS=$NAME
        VER=$VERSION_ID
    else
        error "Sistema operacional não suportado"
    fi
    
    case $OS in
        "Ubuntu"*)
            if [[ "$VER" < "20.04" ]]; then
                error "Ubuntu 20.04 ou superior necessário"
            fi
            PACKAGE_MANAGER="apt"
            ;;
        "Debian"*)
            if [[ "$VER" < "11" ]]; then
                error "Debian 11 ou superior necessário"
            fi
            PACKAGE_MANAGER="apt"
            ;;
        *)
            error "Sistema operacional não suportado: $OS"
            ;;
    esac
    
    log "Sistema detectado: $OS $VER ✓"
}

# Verificar recursos do sistema
check_resources() {
    log "Verificando recursos do sistema..."
    
    # Verificar RAM
    RAM_GB=$(free -g | awk 'NR==2{printf "%.0f", $2}')
    if [[ $RAM_GB -lt 4 ]]; then
        error "Mínimo 4GB RAM necessário. Detectado: ${RAM_GB}GB"
    fi
    
    # Verificar espaço em disco
    DISK_GB=$(df -BG / | awk 'NR==2 {print $4}' | sed 's/G//')
    if [[ $DISK_GB -lt 20 ]]; then
        error "Mínimo 20GB espaço livre necessário. Disponível: ${DISK_GB}GB"
    fi
    
    log "Recursos verificados: RAM ${RAM_GB}GB, Disco ${DISK_GB}GB ✓"
}

# Atualizar sistema
update_system() {
    log "Atualizando sistema..."
    $PACKAGE_MANAGER update -y
    $PACKAGE_MANAGER upgrade -y
    $PACKAGE_MANAGER install -y curl wget git unzip software-properties-common apt-transport-https ca-certificates gnupg lsb-release
}

# Instalar Docker
install_docker() {
    log "Instalando Docker..."
    
    # Remover versões antigas
    $PACKAGE_MANAGER remove -y docker docker-engine docker.io containerd runc 2>/dev/null
    
    # Adicionar repositório oficial
    curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o /usr/share/keyrings/docker-archive-keyring.gpg
    echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/docker-archive-keyring.gpg] https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable" | tee /etc/apt/sources.list.d/docker.list > /dev/null
    
    # Instalar Docker
    $PACKAGE_MANAGER update -y
    $PACKAGE_MANAGER install -y docker-ce docker-ce-cli containerd.io
    
    # Iniciar e habilitar Docker
    systemctl start docker
    systemctl enable docker
    
    # Adicionar usuário ao grupo docker
    usermod -aG docker $SUDO_USER 2>/dev/null
    
    log "Docker instalado com sucesso ✓"
}

# Instalar Docker Compose
install_docker_compose() {
    log "Instalando Docker Compose..."
    
    COMPOSE_VERSION=$(curl -s https://api.github.com/repos/docker/compose/releases/latest | grep 'tag_name' | cut -d\" -f4)
    curl -L "https://github.com/docker/compose/releases/download/${COMPOSE_VERSION}/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose
    chmod +x /usr/local/bin/docker-compose
    
    # Criar link simbólico
    ln -sf /usr/local/bin/docker-compose /usr/bin/docker-compose
    
    log "Docker Compose instalado: $(docker-compose --version) ✓"
}

# Instalar Nginx
install_nginx() {
    log "Instalando Nginx..."
    
    $PACKAGE_MANAGER install -y nginx
    systemctl start nginx
    systemctl enable nginx
    
    # Configuração básica de segurança
    cat > /etc/nginx/conf.d/security.conf << EOF
# Security headers
add_header X-Content-Type-Options nosniff;
add_header X-Frame-Options DENY;
add_header X-XSS-Protection "1; mode=block";
add_header Referrer-Policy "strict-origin-when-cross-origin";

# Hide Nginx version
server_tokens off;

# Rate limiting
limit_req_zone \$binary_remote_addr zone=api:10m rate=10r/s;
limit_req_zone \$binary_remote_addr zone=general:10m rate=2r/s;
EOF

    log "Nginx instalado com sucesso ✓"
}

# Instalar Certbot para SSL
install_certbot() {
    log "Instalando Certbot para SSL..."
    
    $PACKAGE_MANAGER install -y certbot python3-certbot-nginx
    
    log "Certbot instalado com sucesso ✓"
}

# Configurar firewall
setup_firewall() {
    log "Configurando firewall..."
    
    # Instalar UFW se não estiver instalado
    $PACKAGE_MANAGER install -y ufw
    
    # Resetar regras
    ufw --force reset
    
    # Regras básicas
    ufw default deny incoming
    ufw default allow outgoing
    
    # Permitir SSH, HTTP, HTTPS
    ufw allow ssh
    ufw allow 80/tcp
    ufw allow 443/tcp
    
    # Ativar firewall
    ufw --force enable
    
    log "Firewall configurado ✓"
}

# Criar estrutura de diretórios
create_directories() {
    log "Criando estrutura de diretórios..."
    
    mkdir -p /opt/macelosetup/{configs,data,logs,backups}
    mkdir -p /opt/macelosetup/data/{postgres,redis,evolution,typebot,n8n,portainer,grafana}
    
    log "Diretórios criados ✓"
}

# Gerar senhas seguras
generate_passwords() {
    log "Gerando senhas seguras..."
    
    # Função para gerar senha aleatória
    generate_password() {
        openssl rand -base64 32 | tr -d "=+/" | cut -c1-25
    }
    
    # Senhas
    DB_PASSWORD=$(generate_password)
    REDIS_PASSWORD=$(generate_password)
    N8N_ENCRYPTION_KEY=$(generate_password)
    EVOLUTION_API_KEY=$(generate_password)
    GRAFANA_ADMIN_PASSWORD=$(generate_password)
    
    # Salvar senhas
    cat > /opt/macelosetup/configs/passwords.env << EOF
# Senhas geradas automaticamente - $(date)
# MANTENHA ESTE ARQUIVO SEGURO!

DB_PASSWORD=${DB_PASSWORD}
REDIS_PASSWORD=${REDIS_PASSWORD}
N8N_ENCRYPTION_KEY=${N8N_ENCRYPTION_KEY}
EVOLUTION_API_KEY=${EVOLUTION_API_KEY}
GRAFANA_ADMIN_PASSWORD=${GRAFANA_ADMIN_PASSWORD}
EOF
    
    chmod 600 /opt/macelosetup/configs/passwords.env
    
    log "Senhas geradas e salvas em /opt/macelosetup/configs/passwords.env ✓"
}

# Criar docker-compose.yml
create_docker_compose() {
    log "Criando configuração Docker Compose..."
    
    cat > /opt/macelosetup/docker-compose.yml << EOF
version: '3.8'

networks:
  macelonet:
    driver: bridge

volumes:
  postgres_data:
  redis_data:
  evolution_data:
  typebot_data:
  n8n_data:
  portainer_data:
  grafana_data:

services:
  # PostgreSQL Database
  postgres:
    image: postgres:15-alpine
    container_name: macelosetup_postgres
    environment:
      POSTGRES_DB: macelosetup
      POSTGRES_USER: macelosetup
      POSTGRES_PASSWORD: ${DB_PASSWORD}
    volumes:
      - postgres_data:/var/lib/postgresql/data
      - /opt/macelosetup/data/postgres:/backup
    networks:
      - macelonet
    restart: unless-stopped
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U macelosetup"]
      interval: 30s
      timeout: 10s
      retries: 3

  # Redis Cache
  redis:
    image: redis:7-alpine
    container_name: macelosetup_redis
    command: redis-server --requirepass ${REDIS_PASSWORD}
    volumes:
      - redis_data:/data
    networks:
      - macelonet
    restart: unless-stopped
    healthcheck:
      test: ["CMD", "redis-cli", "auth", "${REDIS_PASSWORD}", "ping"]
      interval: 30s
      timeout: 10s
      retries: 3

  # Evolution API
  evolution:
    image: davidsongomes/evolution-api:latest
    container_name: macelosetup_evolution
    environment:
      DATABASE_URL: postgresql://macelosetup:${DB_PASSWORD}@postgres:5432/macelosetup
      REDIS_URL: redis://:${REDIS_PASSWORD}@redis:6379
      API_KEY: ${EVOLUTION_API_KEY}
      SERVER_PORT: 8080
      CORS_ORIGIN: "*"
      DEL_INSTANCE: "false"
    volumes:
      - evolution_data:/evolution/instances
    networks:
      - macelonet
    depends_on:
      postgres:
        condition: service_healthy
      redis:
        condition: service_healthy
    restart: unless-stopped
    ports:
      - "8080:8080"

  # Typebot
  typebot:
    image: baptistearno/typebot-builder:latest
    container_name: macelosetup_typebot
    environment:
      DATABASE_URL: postgresql://macelosetup:${DB_PASSWORD}@postgres:5432/macelosetup
      NEXTAUTH_URL: https://${TYPEBOT_SUBDOMAIN}.${DOMAIN}
      NEXTAUTH_SECRET: ${N8N_ENCRYPTION_KEY}
      ENCRYPTION_SECRET: ${N8N_ENCRYPTION_KEY}
    networks:
      - macelonet
    depends_on:
      postgres:
        condition: service_healthy
    restart: unless-stopped
    ports:
      - "3001:3000"

  # n8n
  n8n:
    image: n8nio/n8n:latest
    container_name: macelosetup_n8n
    environment:
      DB_TYPE: postgresdb
      DB_POSTGRESDB_HOST: postgres
      DB_POSTGRESDB_PORT: 5432
      DB_POSTGRESDB_DATABASE: macelosetup
      DB_POSTGRESDB_USER: macelosetup
      DB_POSTGRESDB_PASSWORD: ${DB_PASSWORD}
      N8N_ENCRYPTION_KEY: ${N8N_ENCRYPTION_KEY}
      WEBHOOK_URL: https://${N8N_SUBDOMAIN}.${DOMAIN}/
      GENERIC_TIMEZONE: America/Sao_Paulo
    volumes:
      - n8n_data:/home/node/.n8n
    networks:
      - macelonet
    depends_on:
      postgres:
        condition: service_healthy
    restart: unless-stopped
    ports:
      - "5678:5678"

  # Portainer
  portainer:
    image: portainer/portainer-ce:latest
    container_name: macelosetup_portainer
    volumes:
      - /var/run/docker.sock:/var/run/docker.sock
      - portainer_data:/data
    networks:
      - macelonet
    restart: unless-stopped
    ports:
      - "9000:9000"

  # Grafana
  grafana:
    image: grafana/grafana:latest
    container_name: macelosetup_grafana
    environment:
      GF_SECURITY_ADMIN_PASSWORD: ${GRAFANA_ADMIN_PASSWORD}
      GF_USERS_ALLOW_SIGN_UP: "false"
      GF_SERVER_DOMAIN: ${GRAFANA_SUBDOMAIN}.${DOMAIN}
    volumes:
      - grafana_data:/var/lib/grafana
    networks:
      - macelonet
    restart: unless-stopped
    ports:
      - "3000:3000"

EOF

    log "Docker Compose criado ✓"
}

# Configurar Nginx para os serviços
configure_nginx() {
    log "Configurando Nginx para os serviços..."
    
    # Evolution API
    cat > /etc/nginx/sites-available/${EVOLUTION_SUBDOMAIN}.${DOMAIN} << EOF
server {
    listen 80;
    server_name ${EVOLUTION_SUBDOMAIN}.${DOMAIN};
    
    location / {
        proxy_pass http://localhost:8080;
        proxy_http_version 1.1;
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_cache_bypass \$http_upgrade;
        
        # Rate limiting
        limit_req zone=api burst=20 nodelay;
    }
}
EOF

    # Typebot
    cat > /etc/nginx/sites-available/${TYPEBOT_SUBDOMAIN}.${DOMAIN} << EOF
server {
    listen 80;
    server_name ${TYPEBOT_SUBDOMAIN}.${DOMAIN};
    
    location / {
        proxy_pass http://localhost:3001;
        proxy_http_version 1.1;
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_cache_bypass \$http_upgrade;
        
        # Rate limiting
        limit_req zone=general burst=10 nodelay;
    }
}
EOF

    # n8n
    cat > /etc/nginx/sites-available/${N8N_SUBDOMAIN}.${DOMAIN} << EOF
server {
    listen 80;
    server_name ${N8N_SUBDOMAIN}.${DOMAIN};
    
    location / {
        proxy_pass http://localhost:5678;
        proxy_http_version 1.1;
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_cache_bypass \$http_upgrade;
        
        # Rate limiting
        limit_req zone=general burst=10 nodelay;
    }
}
EOF

    # Portainer
    cat > /etc/nginx/sites-available/${PORTAINER_SUBDOMAIN}.${DOMAIN} << EOF
server {
    listen 80;
    server_name ${PORTAINER_SUBDOMAIN}.${DOMAIN};
    
    location / {
        proxy_pass http://localhost:9000;
        proxy_http_version 1.1;
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_cache_bypass \$http_upgrade;
        
        # Rate limiting
        limit_req zone=general burst=5 nodelay;
    }
}
EOF

    # Grafana
    cat > /etc/nginx/sites-available/${GRAFANA_SUBDOMAIN}.${DOMAIN} << EOF
server {
    listen 80;
    server_name ${GRAFANA_SUBDOMAIN}.${DOMAIN};
    
    location / {
        proxy_pass http://localhost:3000;
        proxy_http_version 1.1;
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
        proxy_cache_bypass \$http_upgrade;
        
        # Rate limiting
        limit_req zone=general burst=5 nodelay;
    }
}
EOF

    # Habilitar sites
    ln -sf /etc/nginx/sites-available/${EVOLUTION_SUBDOMAIN}.${DOMAIN} /etc/nginx/sites-enabled/
    ln -sf /etc/nginx/sites-available/${TYPEBOT_SUBDOMAIN}.${DOMAIN} /etc/nginx/sites-enabled/
    ln -sf /etc/nginx/sites-available/${N8N_SUBDOMAIN}.${DOMAIN} /etc/nginx/sites-enabled/
    ln -sf /etc/nginx/sites-available/${PORTAINER_SUBDOMAIN}.${DOMAIN} /etc/nginx/sites-enabled/
    ln -sf /etc/nginx/sites-available/${GRAFANA_SUBDOMAIN}.${DOMAIN} /etc/nginx/sites-enabled/
    
    # Desabilitar site padrão
    rm -f /etc/nginx/sites-enabled/default
    
    # Testar configuração
    nginx -t || error "Erro na configuração do Nginx"
    systemctl reload nginx
    
    log "Nginx configurado para todos os serviços ✓"
}

# Iniciar serviços
start_services() {
    log "Iniciando serviços..."
    
    cd /opt/macelosetup
    
    # Carregar variáveis de ambiente
    set -a
    source /opt/macelosetup/configs/passwords.env
    set +a
    
    # Iniciar containers
    docker-compose up -d
    
    # Aguardar serviços iniciarem
    log "Aguardando serviços iniciarem..."
    sleep 30
    
    # Verificar status dos containers
    docker-compose ps
    
    log "Serviços iniciados ✓"
}

# Configurar SSL
setup_ssl() {
    log "Configurando SSL para todos os domínios..."
    
    # Solicitar certificados SSL
    certbot --nginx -d ${EVOLUTION_SUBDOMAIN}.${DOMAIN} -d ${TYPEBOT_SUBDOMAIN}.${DOMAIN} -d ${N8N_SUBDOMAIN}.${DOMAIN} -d ${PORTAINER_SUBDOMAIN}.${DOMAIN} -d ${GRAFANA_SUBDOMAIN}.${DOMAIN} --email ${ADMIN_EMAIL} --agree-tos --non-interactive --redirect
    
    # Configurar renovação automática
    echo "0 12 * * * /usr/bin/certbot renew --quiet" | crontab -
    
    log "SSL configurado para todos os domínios ✓"
}

# Criar script de backup
create_backup_script() {
    log "Criando script de backup..."
    
    cat > /opt/macelosetup/backup.sh << 'EOF'
#!/bin/bash

# Backup script para MaceloSetup
BACKUP_DIR="/opt/macelosetup/backups"
DATE=$(date +%Y%m%d_%H%M%S)
BACKUP_NAME="macelosetup_backup_${DATE}"

# Criar diretório de backup
mkdir -p "${BACKUP_DIR}/${BACKUP_NAME}"

# Backup dos dados dos containers
docker-compose -f /opt/macelosetup/docker-compose.yml exec -T postgres pg_dumpall -U macelosetup > "${BACKUP_DIR}/${BACKUP_NAME}/postgres_dump.sql"

# Backup dos volumes
docker run --rm -v macelosetup_evolution_data:/data -v ${BACKUP_DIR}/${BACKUP_NAME}:/backup alpine tar czf /backup/evolution_data.tar.gz -C /data .
docker run --rm -v macelosetup_typebot_data:/data -v ${BACKUP_DIR}/${BACKUP_NAME}:/backup alpine tar czf /backup/typebot_data.tar.gz -C /data .
docker run --rm -v macelosetup_n8n_data:/data -v ${BACKUP_DIR}/${BACKUP_NAME}:/backup alpine tar czf /backup/n8n_data.tar.gz -C /data .

# Backup das configurações
cp -r /opt/macelosetup/configs "${BACKUP_DIR}/${BACKUP_NAME}/"
cp /opt/macelosetup/docker-compose.yml "${BACKUP_DIR}/${BACKUP_NAME}/"

# Compactar backup
tar czf "${BACKUP_DIR}/${BACKUP_NAME}.tar.gz" -C "${BACKUP_DIR}" "${BACKUP_NAME}"
rm -rf "${BACKUP_DIR}/${BACKUP_NAME}"

# Manter apenas os 7 backups mais recentes
find ${BACKUP_DIR} -name "macelosetup_backup_*.tar.gz" -mtime +7 -delete

echo "Backup criado: ${BACKUP_DIR}/${BACKUP_NAME}.tar.gz"
EOF

    chmod +x /opt/macelosetup/backup.sh
    
    # Agendar backup diário às 2h
    echo "0 2 * * * /opt/macelosetup/backup.sh" | crontab -
    
    log "Script de backup criado e agendado ✓"
}

# Mostrar informações finais
show_final_info() {
    clear
    echo -e "${GREEN}"
    echo "======================================================"
    echo "          INSTALAÇÃO CONCLUÍDA COM SUCESSO!         "
    echo "======================================================"
    echo -e "${NC}"
    
    echo -e "${BLUE}🌐 URLs dos Serviços:${NC}"
    echo "Evolution API: https://${EVOLUTION_SUBDOMAIN}.${DOMAIN}"
    echo "Typebot: https://${TYPEBOT_SUBDOMAIN}.${DOMAIN}"
    echo "n8n: https://${N8N_SUBDOMAIN}.${DOMAIN}"
    echo "Portainer: https://${PORTAINER_SUBDOMAIN}.${DOMAIN}"
    echo "Grafana: https://${GRAFANA_SUBDOMAIN}.${DOMAIN}"
    echo ""
    
    echo -e "${YELLOW}🔑 Credenciais importantes:${NC}"
    echo "Arquivo de senhas: /opt/macelosetup/configs/passwords.env"
    echo "Evolution API Key: ${EVOLUTION_API_KEY}"
    echo "Grafana Admin: admin / ${GRAFANA_ADMIN_PASSWORD}"
    echo ""
    
    echo -e "${BLUE}📋 Comandos úteis:${NC}"
    echo "Ver logs: docker-compose -f /opt/macelosetup/docker-compose.yml logs -f"
    echo "Reiniciar: docker-compose -f /opt/macelosetup/docker-compose.yml restart"
    echo "Parar: docker-compose -f /opt/macelosetup/docker-compose.yml down"
    echo "Backup: /opt/macelosetup/backup.sh"
    echo ""
    
    echo -e "${GREEN}✅ Próximos passos:${NC}"
    echo "1. Configure seus domínios DNS para apontar para este servidor"
    echo "2. Acesse o Portainer para gerenciar containers"
    echo "3. Configure suas automações no n8n"
    echo "4. Integre Evolution API com WhatsApp Business"
    echo ""
    
    echo -e "${BLUE}📧 Suporte: ${ADMIN_EMAIL}${NC}"
    echo -e "${BLUE}🔗 Powered by @marceloagentedigital${NC}"
}

# Menu de instalação
show_menu() {
    echo -e "${BLUE}Escolha o tipo de instalação:${NC}"
    echo "1) Instalação Completa (recomendado)"
    echo "2) Instalação Básica (Docker, Nginx, SSL)"
    echo "3) Apenas Ferramentas de Marketing"
    echo "4) Personalizada"
    echo "5) Sair"
    echo ""
    read -p "Digite sua opção [1-5]: " choice
    
    case $choice in
        1) INSTALL_MODE="full" ;;
        2) INSTALL_MODE="basic" ;;
        3) INSTALL_MODE="marketing" ;;
        4) INSTALL_MODE="custom" ;;
        5) exit 0 ;;
        *) echo "Opção inválida!" && sleep 2 && show_menu ;;
    esac
}

# Função principal
main() {
    show_banner
    
    # Verificações iniciais
    check_root
    check_system
    check_resources
    
    # Menu de instalação
    if [[ $# -eq 0 ]]; then
        show_menu
    fi
    
    # Processar argumentos
    while [[ $# -gt 0 ]]; do
        case $1 in
            --mode=*)
                INSTALL_MODE="${1#*=}"
                shift
                ;;
            --domain=*)
                DOMAIN="${1#*=}"
                shift
                ;;
            --email=*)
                ADMIN_EMAIL="${1#*=}"
                shift
                ;;
            --help)
                echo "Uso: $0 [--mode=full|basic|marketing|custom] [--domain=exemplo.com] [--email=admin@exemplo.com]"
                exit 0
                ;;
            *)
                error "Parâmetro desconhecido: $1"
                ;;
        esac
    done
    
    log "Iniciando instalação no modo: $INSTALL_MODE"
    
    # Instalação base
    if [[ "$INSTALL_MODE" == "full" || "$INSTALL_MODE" == "basic" || "$INSTALL_MODE" == "marketing" ]]; then
        update_system
        install_docker
        install_docker_compose
        install_nginx
        install_certbot
        setup_firewall
        create_directories
    fi
    
    # Ferramentas de marketing
    if [[ "$INSTALL_MODE" == "full" || "$INSTALL_MODE" == "marketing" ]]; then
        generate_passwords
        create_docker_compose
        configure_nginx
        start_services
        
        # Aguardar um pouco antes de configurar SSL
        log "Aguardando serviços estabilizarem antes de configurar SSL..."
        sleep 60
        
        setup_ssl
    fi
    
    # Ferramentas adicionais (apenas no modo completo)
    if [[ "$INSTALL_MODE" == "full" ]]; then
        create_backup_script
    fi
    
    show_final_info
}

# Executar função principal
main "$@"
