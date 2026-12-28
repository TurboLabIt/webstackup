#!/usr/bin/env bash

## bash-fx
if [ -f "/usr/local/turbolab.it/bash-fx/bash-fx.sh" ]; then
  source "/usr/local/turbolab.it/bash-fx/bash-fx.sh"
else
  if [ -z $(command -v curl) ]; then sudo apt update && sudo apt install curl -y; fi
  source <(curl -s https://raw.githubusercontent.com/TurboLabIt/bash-fx/main/bash-fx.sh)
fi
## bash-fx is ready


fxHeader "🔏 HTTPS CERTIFICATE GENERATOR"
rootCheck


## acme-dns-client checks one nameserver only, but Let's Encrypt may ask any of them: wait for them all
function wsuWaitForAcmeDnsCname()
{
  local DOMAIN=${1#\*.}
  local RECORD=_acme-challenge.${DOMAIN}

  fxTitle "⏳ Checking ${RECORD} on every nameserver..."

  local TARGET=$(grep -oP "\"${DOMAIN}\":\s*\{[^}]*?\"fulldomain\":\s*\"\K[^\"]+" /etc/acmedns/clientstorage.json)
  if [ -z "${TARGET}" ]; then
    fxCatastrophicError "The registration of ##${DOMAIN}## on acme-dns.io failed"
  fi

  local ZONE=${DOMAIN}
  local NAMESERVERS
  while [ -z "${NAMESERVERS}" ] && [[ "${ZONE}" == *.* ]]; do
    NAMESERVERS=$(dig +noall +answer NS "${ZONE}" @8.8.8.8 | awk -v zone="${ZONE}." '$4 == "NS" && $1 == zone {print $5}')
    ZONE=${ZONE#*.}
  done

  ## a nameserver may be a pool of servers, not updated all at once: one good round isn't enough
  local GOOD_ROUNDS=0
  while [ "${GOOD_ROUNDS}" -lt 3 ]; do

    local MISSING=
    local NAMESERVER
    for NAMESERVER in ${NAMESERVERS}; do

      ## random bufsize: some nameservers (Aruba) cache the "not found" answer to an identical query for up to 1 hour.
      ## An unreachable nameserver (";; ...") is ignored
      local ANSWER=$(dig +short +time=3 +tries=2 +bufsize=$((RANDOM + 1000)) CNAME "${RECORD}" "@${NAMESERVER}")
      if [ "${ANSWER}" != "${TARGET}." ] && [[ "${ANSWER}" != ";;"* ]]; then
        MISSING="${MISSING} ${NAMESERVER}"
      fi
    done

    if [ -z "${MISSING}" ]; then
      ((GOOD_ROUNDS++))
      fxOK "Check ${GOOD_ROUNDS} of 3 passed"
    else
      GOOD_ROUNDS=0
      fxInfo "$(date +%T) Not there yet:${MISSING}"
    fi

    if [ "${GOOD_ROUNDS}" -lt 3 ]; then
      fxCountdown 10
    fi
  done
}


## all the domains go into a single certificate, named after the first one
WSU_HTTPS_DOMAINS=()

function wsuAddDomain()
{
  local DOMAIN=$1

  if fxInArray "${DOMAIN}" "${WSU_HTTPS_DOMAINS[@]}"; then
    fxInfo "##${DOMAIN}## is already in the list. Skipping 🦘"
    return
  fi

  WSU_HTTPS_DOMAINS+=("${DOMAIN}")
  fxOK "OK, working on ##${DOMAIN}##"


  fxTitle "🌍 WWW check"
  local DOT_COUNT=$(grep -o '\.' <<< "${DOMAIN}" | wc -l)

  if [ "${DOT_COUNT}" -ne 1 ]; then
    fxInfo "The domain ##${DOMAIN}## is NOT second-level. Skipping WWW 🦘"
    return
  fi

  fxOK "Great, ##${DOMAIN}## is a second-level domain!"

  ## no "-n 1" here: with "y + Enter", the Enter would answer the next question ("no more domains")
  echo "🤖 Add WWW.${DOMAIN} to the certificate too? Hit Enter for 'yes'"
  local REPLY
  read -p ">> " -r REPLY  < /dev/tty
  if [[ ! "$REPLY" =~ ^[Nn0] ]]; then
    WSU_HTTPS_DOMAINS+=("www.${DOMAIN}")
  fi
}


fxTitle "📛 Enter the domain"
fxInfo "For example: \"turbolab.it\" or \"next.turbolab.it\""
while [ -z "$WSU_MAP_DOMAIN_DEFAULT" ]; do

  echo "🤖 Provide the domain ⚠️ no 'WWW.' here!"
  read -p ">> " WSU_MAP_DOMAIN_DEFAULT  < /dev/tty

done

wsuAddDomain "$WSU_MAP_DOMAIN_DEFAULT"


while true; do

  fxTitle "➕ Another domain?"
  fxInfo "The certificate will include: ##${WSU_HTTPS_DOMAINS[*]}##"
  echo "🤖 Provide another domain to add to the same certificate or hit Enter for no more domains"
  WSU_HTTPS_ANOTHER_DOMAIN=
  read -p ">> " WSU_HTTPS_ANOTHER_DOMAIN  < /dev/tty

  if [ -z "$WSU_HTTPS_ANOTHER_DOMAIN" ]; then
    break
  fi

  wsuAddDomain "$WSU_HTTPS_ANOTHER_DOMAIN"

done


fxTitle "🕵️ Choose the validation method"
fxInfo "webroot: Let's Encrypt connects to this server on port 80"
fxInfo "dns: no open ports required, but you must add a CNAME record to the domain (one-time)"
while [ "$WSU_HTTPS_VALIDATION" != "webroot" ] && [ "$WSU_HTTPS_VALIDATION" != "dns" ]; do

  echo "🤖 Type ##dns## or hit Enter for ##webroot##"
  read -p ">> " WSU_HTTPS_VALIDATION  < /dev/tty
  WSU_HTTPS_VALIDATION=${WSU_HTTPS_VALIDATION,,}

  if [ -z "$WSU_HTTPS_VALIDATION" ]; then
    WSU_HTTPS_VALIDATION=webroot
  fi

done

fxOK "OK, validating via ##$WSU_HTTPS_VALIDATION##"


if [ "$WSU_HTTPS_VALIDATION" = "webroot" ]; then

  fxTitle "📂 Enter the path to webroot directory"
  fxInfo "It's one for the whole certificate: every domain must serve the files from here"
  WSU_WEBROOT_PATH_DEFAULT=/var/www/${WSU_MAP_DOMAIN_DEFAULT}/public
  while [ -z "$WSU_WEBROOT_PATH" ]; do

    echo "🤖 Provide the path (use TAB!) or hit Enter for ##${WSU_WEBROOT_PATH_DEFAULT}##"
    read -ep ">> " WSU_WEBROOT_PATH  < /dev/tty
    if [ -z "$WSU_WEBROOT_PATH" ]; then
      WSU_WEBROOT_PATH=$WSU_WEBROOT_PATH_DEFAULT
    fi

  done

  WSU_WEBROOT_PATH=${WSU_WEBROOT_PATH%*/}/
  fxOK "Aye, aye! The webroot path is ##$WSU_WEBROOT_PATH##"
fi


fxTitle "✉️ Provide the administrator email address"
fxInfo "It's required to create an account"
while [ -z "$WSU_HTTPS_EMAIL_ADDRESS" ]; do

  echo "🤖 Provide the email address"
  read -p ">> " WSU_HTTPS_EMAIL_ADDRESS  < /dev/tty

done

fxOK "OK, ##$WSU_HTTPS_EMAIL_ADDRESS##"


## letsencrypt-install.sh installs both. It asks for confirmation before deleting the existing certificates
if [ -z "$(command -v certbot)" ] || { [ "$WSU_HTTPS_VALIDATION" = "dns" ] && [ -z "$(command -v acme-dns-client)" ]; }; then
  curl -s https://raw.githubusercontent.com/TurboLabIt/webstackup/master/script/https/letsencrypt-install.sh | sudo bash
fi


if [ "$WSU_HTTPS_VALIDATION" = "dns" ]; then

  if [ -z "$(command -v acme-dns-client)" ]; then
    fxCatastrophicError "acme-dns-client is missing: the validation via DNS isn't available"
  fi

  fxTitle "📇 Linking the domain to acme-dns.io..."
  fxWarning "By adding the CNAME record, you allow the owner of acme-dns.io to request certificates for the domain too"
  fxInfo "You can stop with CTRL+C and run this script again later: the CNAME record to add won't change"

  ## --dangerous: without it, acme-dns-client just prints the warning above and exits
  ## <<< n: no questions, "no" to them all: the CAA record isn't required, wsuWaitForAcmeDnsCname waits for the CNAME record
  for WSU_ACME_DNS_DOMAIN in "${WSU_HTTPS_DOMAINS[@]}"; do
    acme-dns-client register --dangerous -d "${WSU_ACME_DNS_DOMAIN}" -s https://auth.acme-dns.io <<< n
  done

  if [ -z "$(command -v dig)" ]; then
    apt update && apt install dnsutils -y
  fi

  for WSU_ACME_DNS_DOMAIN in "${WSU_HTTPS_DOMAINS[@]}"; do
    wsuWaitForAcmeDnsCname "${WSU_ACME_DNS_DOMAIN}"
  done

  ## --no-directory-hooks: the zzfirewall hook would open HTTP(s) to everyone for nothing
  WSU_CERTBOT_VALIDATION="--manual --preferred-challenges dns --manual-auth-hook acme-dns-client --no-directory-hooks"

else

  WSU_CERTBOT_VALIDATION="--webroot -w ${WSU_WEBROOT_PATH}"
fi


fxTitle "Building command..."
## --cert-name: when some of the domains already have a certificate, certbot would pick by itself which one to replace
WSU_HTTPS_DOMAINS_LIST=$(IFS=,; echo "${WSU_HTTPS_DOMAINS[*]}")
WSU_CERTBOT_REQUEST="certbot certonly --email $WSU_HTTPS_EMAIL_ADDRESS --no-eff-email --agree-tos ${WSU_CERTBOT_VALIDATION} --cert-name ${WSU_MAP_DOMAIN_DEFAULT#\*.} -d ${WSU_HTTPS_DOMAINS_LIST}"
fxMessage "${WSU_CERTBOT_REQUEST}"


fxTitle "Requesting certificate (dry-run)..."
$WSU_CERTBOT_REQUEST --dry-run

if [ $? -ne 0 ]; then

  fxCatastrophicError "Failure!" proceed

else

  fxOK "dry-run worked! Doing it for real..."

  fxTitle "Requesting..."
  $WSU_CERTBOT_REQUEST

  if [ -f "/etc/letsencrypt/renewal-hooks/deploy/webstackup-certificate-renewal-action.sh" ]; then
    bash "/etc/letsencrypt/renewal-hooks/deploy/webstackup-certificate-renewal-action.sh"
  fi

fi


fxEndFooter
