#!/bin/bash
# Проверка Задачи 46. Запуск в WSL, из папки задачи (day29/task46):
#   bash check_task46.sh      — всё
#   bash check_task46.sh 2    — только шаг 2 (и так же 1…4)
# Шаг 1: ответы из answers.txt сравниваются с тем, что curl -v показывает
#        про api.telegram.org прямо сейчас.
# Шаги 2–3: cert_check.sh запускается двумя способами:
#   - с «учебными сайтами»: на время запуска проверка подкладывает свои заглушки curl
#     и openssl (во временной папке, первой в PATH). Они никуда не ходят, а отвечают так,
#     как нужно проверке: сертификат просрочен, не то имя, самоподписанный, сайт молчит,
#     сертификату осталось 3, 7, 14 дней… Сертификаты для них проверка выпускает сама,
#     настоящим openssl, во временной папке. Все остальные команды openssl (x509 и др.) —
#     настоящие;
#   - по-настоящему: настоящие curl и openssl, сайты api.telegram.org и
#     expired.x1.test-certs.letsencrypt.org (тестовый сайт Let's Encrypt с просроченным сертификатом).
#   Твои файлы проверка не меняет.

cd "$(dirname "$0")" || exit 1
EXPIRED_SITE=expired.x1.test-certs.letsencrypt.org
STEP="${1:-all}"
PASS=0
FAIL=0

ok()   { echo "  ✅ $1"; PASS=$((PASS + 1)); }
bad()  { echo "  ❌ $1"; FAIL=$((FAIL + 1)); }
note() { echo "  ℹ️  $1"; }
run_step() { [ "$STEP" == "all" ] || [ "$STEP" == "$1" ]; }

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

REAL_OPENSSL=$(command -v openssl)
REAL_CURL=$(command -v curl)
if [ -z "$REAL_OPENSSL" ] || [ -z "$REAL_CURL" ]; then
    echo "  ❌ нет curl или openssl — поставь: sudo apt install curl openssl"
    exit 1
fi

# show текст — в одну строку (⏎ вместо перевода строки), не длиннее 300 символов
show() {
    local s="${1//$'\n'/ ⏎ }"
    if [ "${#s}" -gt 300 ]; then s="${s:0:300} …"; fi
    echo "$s"
}
# hint текст — подсказка, но одна и та же только один раз
SHOWN=""
hint() {
    case "$SHOWN" in *"|$1|"*) return ;; esac
    SHOWN="$SHOWN|$1|"
    note "$1"
}
# norm текст → без \r, пробелы по краям убраны, подряд идущие пробелы — один
norm() { echo "$1" | tr -d '\r' | tr -s ' \t' ' ' | sed 's/^ //; s/ $//'; }


# --- что curl говорит о сайте прямо сейчас (по-настоящему) ---
# live_curl хост → LIVE_CODE, LIVE_REASON (первая строка ошибки curl без «curl: (N) »)
live_curl() {
    local err
    err=$("$REAL_CURL" -sS -o /dev/null --max-time 10 "https://$1/" 2>&1)
    LIVE_CODE=$?
    LIVE_REASON=$(echo "$err" | head -n 1 | cut -d' ' -f3-)
}
# live_days хост → LIVE_DAYS, LIVE_DATE (полных дней до конца срока и дата конца в UTC)
live_days() {
    local end
    end=$("$REAL_OPENSSL" s_client -connect "$1:443" -servername "$1" < /dev/null 2> /dev/null \
        | "$REAL_OPENSSL" x509 -noout -enddate 2> /dev/null | cut -d= -f2)
    LIVE_DAYS=""; LIVE_DATE=""
    [ -z "$end" ] && return 1
    LIVE_DAYS=$(( ($(date -d "$end" +%s) - $(date +%s)) / 86400 ))
    LIVE_DATE=$(date -u -d "$end" +%F)
}


# --- answers.txt ---
# answer ключ → значение строки «ключ: значение» (пробелы по краям убраны, \r убран)
answer() {
    [ -f answers.txt ] || return 0
    norm "$(grep -m 1 "^$1:" answers.txt | cut -d: -f2-)"
}


# --- «учебные сайты»: заглушки curl и openssl ---
FAKEBIN="$TMP/fakebin"
CERTDIR="$TMP/certs"
mkdir -p "$FAKEBIN" "$CERTDIR"

cat > "$FAKEBIN/curl" <<'SH'
#!/bin/bash
# Заглушка curl для проверки Задачи 46: никуда не ходит, отвечает из своей таблицы.
# Сообщения об ошибках — как у настоящего curl 8.18 (Ubuntu 26.04).
printf '%s\n' "$*" >> "$FAKE_LOG"
silent=0; showerr=0; out=""; maxt=""; url=""; insecure=0
while [ "$#" -gt 0 ]; do
    a=$1
    case "$a" in
        --silent) silent=1 ;;
        --show-error) showerr=1 ;;
        --insecure) insecure=1 ;;
        --output) out=$2; shift ;;
        --output=*) out=${a#*=} ;;
        --max-time) maxt=$2; shift ;;
        --max-time=*) maxt=${a#*=} ;;
        --*) ;;
        -?*)
            flags=${a#-}
            while [ -n "$flags" ]; do
                c=${flags:0:1}; flags=${flags:1}
                case "$c" in
                    s) silent=1 ;;
                    S) showerr=1 ;;
                    k) insecure=1 ;;
                    o) if [ -n "$flags" ]; then out=$flags; else out=$2; shift; fi; flags="" ;;
                    m) if [ -n "$flags" ]; then maxt=$flags; else maxt=$2; shift; fi; flags="" ;;
                    w|H|X|d|A|e|u|x|U|T|r|C|c|b|E|K|F|Y|y|z) if [ -z "$flags" ]; then shift; fi; flags="" ;;
                esac
            done ;;
        *) url=$a ;;
    esac
    shift
done
host=${url#*://}; host=${host%%/*}; host=${host%%:*}
code=0; msg=""
case "$host" in
    expired.test)    code=60; msg="SSL certificate OpenSSL verify result: certificate has expired (10)" ;;
    wronghost.test)  code=60; msg="SSL: no alternative certificate subject name matches target hostname 'wronghost.test'" ;;
    selfsigned.test) code=60; msg="SSL certificate OpenSSL verify result: self-signed certificate (18)" ;;
    down.test)       code=7;  msg="Failed to connect to down.test port 443 after 0 ms: Could not connect to server" ;;
    slow.test)       code=28; msg="Connection timed out after ${maxt:-134}000 milliseconds" ;;
    nodns.test)      code=6;  msg="Could not resolve host: nodns.test" ;;
    notls.test)      code=35; msg="TLS connect error: error:0A00010B:SSL routines::wrong version number" ;;
esac
if [ "$insecure" -eq 1 ] && [ "$code" -eq 60 ]; then code=0; fi
if [ "$silent" -eq 0 ]; then
    echo "  % Total    % Received % Xferd  Average Speed   Time    Time     Time  Current" >&2
fi
if [ "$code" -ne 0 ]; then
    if [ "$silent" -eq 0 ] || [ "$showerr" -eq 1 ]; then
        echo "curl: ($code) $msg" >&2
        if [ "$code" -eq 60 ]; then
            printf '%s\n' "More details here: https://curl.se/docs/sslcerts.html" "" \
                "curl failed to verify the legitimacy of the server and therefore could not" \
                "establish a secure connection to it. To learn more about this situation and" \
                "how to fix it, please visit the webpage mentioned above." >&2
        fi
    fi
    exit "$code"
fi
page="<html><body>Welcome to $host</body></html>"
if [ -z "$out" ] || [ "$out" == "-" ]; then echo "$page"
elif [ "$out" != "/dev/null" ]; then echo "$page" > "$out"; fi
exit 0
SH

cat > "$FAKEBIN/openssl" <<'SH'
#!/bin/bash
# Заглушка openssl для проверки Задачи 46: s_client никуда не ходит, а отдаёт сертификат
# из папки проверки. Все остальные команды (x509 и др.) — настоящий openssl.
if [ "$1" != "s_client" ]; then exec "$REAL_OPENSSL" "$@"; fi
printf '%s\n' "$*" >> "$FAKE_SSL_LOG"
shift
connect=""; sni=""
while [ "$#" -gt 0 ]; do
    case "$1" in
        -connect) connect=$2; shift ;;
        -servername) sni=$2; shift ;;
    esac
    shift
done
# Настоящий s_client после рукопожатия ждёт, что ты будешь печатать: вход должен быть закрыт.
read -r -t 0.3 _
if [ "$?" -gt 128 ]; then echo "STDIN_OPEN" >> "$FAKE_SSL_LOG"; fi
chost=${connect%:*}
port=""
[[ "$connect" == *:* ]] && port=${connect##*:}
if [ -z "$connect" ]; then
    echo "s_client: no -connect, using localhost:4433" >&2
    echo "connect:errno=111" >&2; exit 1
fi
if [ "$port" != "443" ] || [ "$chost" == "nocert.test" ] || [ "$chost" == "down.test" ]; then
    echo "Connecting to 127.0.0.1" >&2
    echo "40D7C0B1E87F0000:error:8000006F:system library:BIO_connect:Connection refused:../crypto/bio/bio_sock2.c:183:calling connect()" >&2
    echo "connect:errno=111" >&2; exit 1
fi
name=$sni
if [ -z "$sni" ]; then echo "NO_SNI" >> "$FAKE_SSL_LOG"; name=default.test; fi
cert="$CERTDIR/$name.crt"
[ -f "$cert" ] || cert="$CERTDIR/default.test.crt"
echo "Connecting to 127.0.0.1" >&2
echo "depth=0 CN=$name" >&2
echo "verify error:num=18:self-signed certificate" >&2
echo "verify return:1" >&2
echo "CONNECTED(00000003)"
echo "---"
echo "Certificate chain"
echo " 0 s:CN=$name"
echo "   i:CN=$name"
echo "---"
echo "Server certificate"
cat "$cert"
echo "subject=CN=$name"
echo "issuer=CN=$name"
echo "---"
echo "Verify return code: 18 (self-signed certificate)"
echo "---"
echo "DONE"
exit 0
SH
chmod +x "$FAKEBIN/curl" "$FAKEBIN/openssl"

# Сертификаты «учебных сайтов»: имя → сколько полных дней осталось.
# Выпускаем на N+1 день и ждём секунду: к запуску скрипта остаётся ровно N полных дней.
CERTS_READY=0
make_certs() {
    [ "$CERTS_READY" -eq 1 ] && return
    local pair host days
    for pair in ok.test:60 soon.test:10 urgent.test:3 d0.test:0 d7.test:7 d8.test:8 \
                d14.test:14 d15.test:15 d30.test:30 default.test:300; do
        host=${pair%%:*}; days=${pair##*:}
        "$REAL_OPENSSL" req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes \
            -keyout "$CERTDIR/$host.key" -out "$CERTDIR/$host.crt" -days $((days + 1)) \
            -subj "/CN=$host" -addext "subjectAltName=DNS:$host" > /dev/null 2>&1
    done
    sleep 1
    CERTS_READY=1
}
# fake_date хост → дата конца срока сертификата учебного сайта (UTC, ГГГГ-ММ-ДД)
fake_date() {
    date -u -d "$("$REAL_OPENSSL" x509 -in "$CERTDIR/$1.crt" -noout -enddate | cut -d= -f2)" +%F
}


# --- cert_check.sh ---
SCRIPT=./cert_check.sh
USAGE="Usage: ./cert_check.sh <host>"
FORM=""   # 2 — только curl (шаг 2), 3 — curl + openssl (шаг 3)

# need_script N — файл есть и запускается; переменные на месте
need_script() {
    local f=cert_check.sh
    if [ ! -f "$f" ]; then bad "нет файла $f в папке задачи"; return 1; fi
    if [ ! -x "$f" ]; then bad "$f не запускается как программа — нет права x (chmod +x cert_check.sh)"; return 1; fi
    if grep -q $'\r' "$f"; then bad "$f: Windows-переводы строк (^M) — в VS Code внизу справа CRLF → LF"; return 1; fi
    if [ "$(head -n 1 "$f")" != "#!/bin/bash" ]; then bad "$f: первая строка не #!/bin/bash"; return 1; fi
    if [ "$(grep -c '^max_wait=' "$f")" -ne 1 ]; then bad "$f: нужна одна строка, которая начинается с max_wait= (сколько секунд ждать сайт)"; return 1; fi
    if grep -Eq '/(usr/)?s?bin/(curl|openssl)([^a-z_]|$)' "$f"; then
        bad "$f: curl и openssl вызывай по имени, без пути (/usr/bin/…): иначе проверка не сможет подложить свои заглушки"
        return 1
    fi
    if grep -Eq '(^|[^a-z_])openssl[[:space:]]' "$f"; then FORM=3; else FORM=2; fi
    if [ "$1" == "3" ]; then
        if [ "$FORM" != "3" ]; then bad "$f: в шаге 3 скрипт читает срок сертификата через openssl — его пока нет"; return 1; fi
        if [ "$(grep -c '^warning_days=' "$f")" -ne 1 ] || [ "$(grep -c '^critical_days=' "$f")" -ne 1 ]; then
            bad "$f: нужны строки warning_days=14 и critical_days=7 — каждая одна, в начале строки, под max_wait"
            return 1
        fi
    fi
    return 0
}

# copy_with "команда sed" → путь к копии скрипта с другими значениями переменных
COPY_N=0
copy_with() {
    COPY_N=$((COPY_N + 1))
    sed "$1" cert_check.sh > "$TMP/copy$COPY_N.sh"
    chmod +x "$TMP/copy$COPY_N.sh"
    echo "$TMP/copy$COPY_N.sh"
}

# run_fake аргументы → OUT, ERR, CODE, CALLS (вызовы curl), SSL_CALLS (вызовы openssl s_client)
RUN_MODE=fake
STDIN_MODE=null
run_fake() {
    RUN_MODE=fake
    : > "$TMP/curl.log"; : > "$TMP/ssl.log"
    if [ "$STDIN_MODE" == "open" ]; then
        # вход скрипта открыт, но пуст — как терминал, в котором никто ничего не печатает
        rm -f "$TMP/fifo"; mkfifo "$TMP/fifo"
        exec 7<> "$TMP/fifo"
        env PATH="$FAKEBIN:$PATH" FAKE_LOG="$TMP/curl.log" FAKE_SSL_LOG="$TMP/ssl.log" \
            REAL_OPENSSL="$REAL_OPENSSL" CERTDIR="$CERTDIR" \
            timeout 20 "$SCRIPT" "$@" > "$TMP/out" 2> "$TMP/err" <&7
        CODE=$?
        exec 7<&-
    else
        env PATH="$FAKEBIN:$PATH" FAKE_LOG="$TMP/curl.log" FAKE_SSL_LOG="$TMP/ssl.log" \
            REAL_OPENSSL="$REAL_OPENSSL" CERTDIR="$CERTDIR" \
            timeout 20 "$SCRIPT" "$@" > "$TMP/out" 2> "$TMP/err" < /dev/null
        CODE=$?
    fi
    OUT=$(cat "$TMP/out")
    ERR=$(cat "$TMP/err")
    CALLS=$(cat "$TMP/curl.log")
    SSL_CALLS=$(cat "$TMP/ssl.log")
}
# run_real аргументы → то же, но по-настоящему
run_real() {
    RUN_MODE=real
    timeout 60 "$SCRIPT" "$@" > "$TMP/out" 2> "$TMP/err" < /dev/null
    CODE=$?
    OUT=$(cat "$TMP/out")
    ERR=$(cat "$TMP/err")
    CALLS=""; SSL_CALLS=""
}
count_lines() { if [ -z "$1" ]; then echo 0; else echo "$1" | grep -vc '^\(NO_SNI\|STDIN_OPEN\)$'; fi; }

# общие подсказки по неверному выводу
explain() {
    if [ "$CODE" -eq 124 ]; then hint "скрипт не закончился вовремя — что-то ждёт ввода или висит"; fi
    if [[ "$OUT" == *"<html>"* ]]; then hint "в выводе — страница сайта: у curl нет -o /dev/null"; fi
    if [[ "$OUT" == *"% Total"* || "$ERR" == *"% Total"* ]]; then hint "в выводе — шкала загрузки curl: нет -s"; fi
    if [[ "$OUT" == *"curl: ("* ]]; then hint "в сообщении осталось «curl: (60)» — убери первые два слова: cut -d' ' -f3-"; fi
    if [[ "$OUT" == *"More details here"* || "$OUT" == *"legitimacy"* ]]; then hint "в сообщение попала вся ошибка curl — нужна только первая строка: head -n 1"; fi
    if [[ "$ERR" == *"curl: ("* ]]; then hint "ошибка curl ушла на экран (stderr), а не в переменную: внутри \$( ) нужен 2>&1"; fi
    if [[ "$OUT" == *"is not trusted: " ]]; then hint "причина пустая. Ошибка curl пустая, если у curl -s без -S, или если stderr не попал в переменную (2>&1)"; fi
    if [[ "$ERR" == *"invalid date"* || "$ERR" == *"invalid input"* ]]; then hint "date не понял дату: «$(echo "$ERR" | grep -m 1 'date')». В date -d должна попасть только дата, без notAfter= (cut -d= -f2)"; fi
    if [[ "$ERR" == *"syntax error"* ]]; then hint "ошибка в \$(( )): «$(echo "$ERR" | grep -m 1 'syntax error')». Похоже, одна из переменных с секундами пустая"; fi
    if [[ "$ERR" == *"integer expression expected"* || "$ERR" == *"integer expected"* ]]; then hint "[ ] сравнивает не число: «$(echo "$ERR" | head -n 1)»"; fi
    if [[ "$ERR" == *"command not found"* ]]; then hint "bash не нашёл команду: «$(echo "$ERR" | grep -m 1 'command not found')»"; fi
    if [[ "$OUT" == *"(curl code 60)"* ]]; then hint "код 60 проверяй первым: иначе его перехватывает ветка «код не 0», и причина теряется"; fi
    if [ "$RUN_MODE" == "fake" ] && [[ "$OUT" == OK:* ]] && [[ "$(echo "$CALLS" | head -n 1)" =~ (expired|wronghost|selfsigned|down|slow|nodns|notls)\.test ]] \
        && ! [[ "$(echo "$CALLS" | head -n 1)" =~ (^|\ )(-[a-zA-Z]*k|--insecure) ]]; then
        hint "скрипт не заметил ошибку curl. Код сохраняется сразу следующей строкой после \$( ): code=\$? — между ними не должно быть других команд"
    fi
    if [ "$RUN_MODE" == "fake" ] && [ "$CODE" -ne 124 ] && [ "$(count_lines "$CALLS")" -eq 0 ] && [ -n "$OUT" ]; then
        hint "скрипт не вызвал curl, а что-то напечатал. curl вызывается по имени, без пути?"
    fi
}

# expect описание ожидаемый_вывод ожидаемый_код [подсказка]
expect() {
    if [ "$OUT" == "$2" ] && [ "$CODE" -eq "$3" ]; then
        ok "$1"
    else
        bad "$1: ждём «$(show "$2")» и код $3; сейчас «$(show "$OUT")», код $CODE"
        explain
        if [ -n "$4" ]; then hint "$4"; fi
    fi
}

# expect_days хост дней статус код описание [подсказка] — строка про срок сертификата учебного сайта.
# Подсказка про пороги — только если дни посчитаны верно, а статус не тот.
expect_days() {
    local want="$3: $1 certificate expires in $2 days ($(fake_date "$1"))" got=""
    if [ "$OUT" == "$want" ] && [ "$CODE" -eq "$4" ]; then
        ok "$5"
        return
    fi
    bad "$5: ждём «$want» и код $4; сейчас «$(show "$OUT")», код $CODE"
    explain
    if [ "$OUT" == "$want" ]; then
        hint "текст верный, а код выхода не тот: OK — 0, WARNING — 1, CRITICAL — 2"
        return
    fi
    if [[ "$OUT" =~ expires\ in\ (-?[0-9]+)\ day ]]; then got=${BASH_REMATCH[1]}; fi
    if [ "$got" == "300" ] || [ "$got" == "299" ]; then
        hint "300 дней — это сертификат, который сервер отдаёт без SNI (по умолчанию). У s_client нет -servername \"\$host\"?"
    elif [ -n "$got" ] && [ "$got" != "$2" ]; then
        hint "дни посчитаны не так: (секунды конца срока − секунды сейчас) / 86400. Сейчас — date +%s, конец срока — date -d \"\$end\" +%s"
    elif [ "$got" == "$2" ] && [[ "$OUT" == "$3: "* ]]; then
        hint "статус и дни верные, а текст — нет: сравни буква в букву со строкой «ждём»"
    elif [ "$got" == "$2" ] && [ -n "$6" ]; then
        hint "$6"
    fi
}

# флаги curl в первом вызове: -o /dev/null, --max-time из max_wait, https://, без -k
check_curl_flags() {
    local first want=$1
    first=$(echo "$CALLS" | head -n 1)
    if [ -z "$first" ]; then return; fi
    if [[ " $first " == *" -k "* || " $first " == *" --insecure "* || "$first" =~ (^| )-[a-zA-Z]*k ]]; then
        bad "curl вызван с -k: проверка сертификата выключена, и скрипт назовёт доверенным любой сертификат. Убери -k"
    fi
    if [[ "$first" =~ (--max-time|-m)[[:space:]=]*([0-9]+) ]]; then
        if [ "${BASH_REMATCH[2]}" == "$want" ]; then ok "curl ждёт не больше \$max_wait секунд (--max-time $want)"
        else bad "curl: --max-time ${BASH_REMATCH[2]}, а в max_wait — $want. Время ожидания берётся из \$max_wait, а не числом"; fi
    else
        bad "у curl нет --max-time \"\$max_wait\": если сайт молчит, скрипт будет ждать минуты"
    fi
    if [[ " $first " != *" -o /dev/null "* && " $first " != *" --output /dev/null "* && ! "$first" =~ -[a-zA-Z]*o\ /dev/null ]]; then
        note "у curl нет -o /dev/null — страница сайта попадает в переменную вместе с ошибкой. Работает, но лишнее: тело ответа нам не нужно"
    fi
    if [[ "$first" == *"https://"* ]]; then ok "curl идёт по https://"
    else bad "curl вызван без https:// в адресе — так сертификат не проверяется: «$(show "$first")»"; fi
}

# флаги s_client в первом вызове: -connect хост:443, -servername, закрытый вход
check_ssl_flags() {
    local first want_host=$1
    first=$(echo "$SSL_CALLS" | grep -v '^\(NO_SNI\|STDIN_OPEN\)$' | head -n 1)
    if [ -z "$first" ]; then bad "скрипт не вызвал openssl s_client"; return; fi
    if [[ " $first " == *" -connect $want_host:443 "* ]]; then ok "s_client: -connect $want_host:443"
    elif [[ " $first " == *" -connect $want_host "* ]]; then bad "s_client: -connect без порта — без него s_client идёт на порт 4433. Нужно -connect \"\$host:443\""
    else bad "s_client: ждём -connect $want_host:443, сейчас «$(show "$first")»"; fi
    if [[ " $first " == *" -servername $want_host "* ]]; then ok "s_client: -servername (SNI) — имя сайта"
    else bad "у s_client нет -servername \"\$host\": без SNI сервер с несколькими сайтами может отдать чужой сертификат (урок, часть 4)"; fi
}


# ---------------------------------------------------------------
if run_step 1; then
    echo "Шаг 1. Сертификат api.telegram.org"
    if [ ! -f answers.txt ]; then
        bad "нет файла answers.txt в папке задачи"
    else
        if grep -q $'\r' answers.txt; then note "в answers.txt Windows-переводы строк (CRLF) — проверка их пропускает, но лучше LF"; fi
        if grep -q '<' answers.txt; then bad "в answers.txt остались <...> — вместо них свои значения, без скобок"; fi
        V=$("$REAL_CURL" -sv -o /dev/null --max-time 10 https://api.telegram.org/ 2>&1)
        VCODE=$?
        if [ "$VCODE" -ne 0 ]; then
            bad "сейчас не удаётся подключиться к https://api.telegram.org (код curl $VCODE) — проверь интернет и запусти проверку ещё раз"
        else
            LIVE_TLS=$(echo "$V" | grep -m 1 'SSL connection using' | awk '{print $5}')
            LIVE_ISSUER=$(norm "$(echo "$V" | grep -m 1 '^\* *issuer:' | sed 's/^\* *issuer: *//')")
            LIVE_EXPIRE=$(norm "$(echo "$V" | grep -m 1 '^\* *expire date:' | sed 's/^\* *expire date: *//')")
            LIVE_NAME=$(echo "$V" | grep -m 1 "cert's \"" | sed "s/.*cert's \"\([^\"]*\)\".*/\1/")

            a=$(answer tls)
            simple() { echo "$1" | tr 'A-Z' 'a-z' | tr -d ' v'; }
            if [ -z "$a" ]; then bad "нет строки tls: в answers.txt"
            elif [ "$(simple "$a")" == "$(simple "$LIVE_TLS")" ]; then ok "tls: $a"
            else bad "tls: «$a», а curl -v показывает $LIVE_TLS — смотри строку SSL connection using"; fi

            a=$(answer issuer)
            if [ -z "$a" ]; then bad "нет строки issuer: в answers.txt"
            elif [ "$a" == "$LIVE_ISSUER" ]; then ok "issuer: $a"
            else
                bad "issuer: «$a» — не совпадает со строкой issuer: в curl -v"
                if [[ "$LIVE_ISSUER" == *"$a"* ]]; then hint "нужна вся строка после «issuer: », а не её часть"; fi
            fi

            a=$(answer expires)
            if [ -z "$a" ]; then bad "нет строки expires: в answers.txt"
            elif [ "$a" == "$LIVE_EXPIRE" ]; then ok "expires: $a"
            else
                bad "expires: «$a», а curl -v показывает «$LIVE_EXPIRE» — смотри строку expire date:"
                hint "если раньше дата совпадала, а теперь нет — сертификат продлили: перепиши строку по новому выводу curl -v"
            fi

            a=$(answer name | tr -d '"')
            if [ -z "$a" ]; then bad "нет строки name: в answers.txt"
            elif [ "$a" == "$LIVE_NAME" ]; then ok "name: $a"
            else bad "name: «$a», а в строке subjectAltName после cert's — «$LIVE_NAME»"; fi
        fi
    fi
fi

if run_step 2; then
    echo "Шаг 2. cert_check.sh — можно ли доверять сертификату"
    if need_script 2; then
        if grep -Eq "^max_wait=[\"']?5[\"']?$" cert_check.sh; then ok "max_wait=5"
        else bad "строка max_wait должна быть ровно max_wait=5 (5 секунд, без пробелов у =)"; fi
        if [ "$FORM" == "3" ]; then
            note "скрипт уже в виде шага 3 — строку OK для доверенного сертификата проверю в шаге 3"
            make_certs
        fi

        # Неверный запуск — до curl
        for args in "" "ok.test extra"; do
            # shellcheck disable=SC2086
            run_fake $args
            n=$(echo "$args" | wc -w)
            if [ -z "$OUT" ] && [ "$ERR" == "$USAGE" ] && [ "$CODE" -eq 3 ]; then ok "аргументов $n — Usage в stderr, код 3"
            else
                bad "аргументов $n: ждём в stderr «$USAGE», в stdout пусто, код 3; сейчас stdout «$(show "$OUT")», stderr «$(show "$ERR")», код $CODE"
                if [ "$OUT" == "$USAGE" ]; then hint "Usage ушёл в stdout — нужен >&2 (урок 11)"; fi
                if [ "$CODE" -eq 3 ] && [[ "$ERR" == Usage:* ]] && [ "$ERR" != "$USAGE" ]; then hint "текст Usage — буква в букву, как в условии: <host> — часть текста"; fi
            fi
            if [ "$(count_lines "$CALLS")" -gt 0 ]; then bad "при неверном запуске скрипт всё равно вызвал curl — проверка аргументов должна быть первой"; fi
        done

        if [ "$FORM" == "2" ]; then
            run_fake ok.test
            expect "сертификат в порядке" "OK: ok.test certificate is trusted" 0
            if [ "$CODE" -eq 0 ] && [ -n "$ERR" ]; then bad "при OK в stderr что-то есть: «$(show "$ERR")»"; fi
        else
            run_fake ok.test
        fi
        check_curl_flags 5
        if [ "$(count_lines "$CALLS")" -gt 1 ]; then note "curl вызван $(count_lines "$CALLS") раза — хватит одного"; fi

        run_fake expired.test
        expect "сертификат просрочен" "CRITICAL: expired.test certificate is not trusted: SSL certificate OpenSSL verify result: certificate has expired (10)" 2
        if [ "$CODE" -eq 2 ] && [ -n "$ERR" ]; then bad "при CRITICAL в stderr что-то есть: «$(show "$ERR")» — ошибка curl должна попасть в переменную (2>&1 внутри \$( ))"; explain; fi

        run_fake wronghost.test
        expect "имя не совпадает" "CRITICAL: wronghost.test certificate is not trusted: SSL: no alternative certificate subject name matches target hostname 'wronghost.test'" 2

        run_fake selfsigned.test
        expect "самоподписанный сертификат" "CRITICAL: selfsigned.test certificate is not trusted: SSL certificate OpenSSL verify result: self-signed certificate (18)" 2

        run_fake down.test
        expect "порт закрыт (код curl 7)" "CRITICAL: down.test has no HTTPS connection (curl code 7)" 2
        if [[ "$OUT" == *"is not trusted"* ]]; then hint "любой код curl, кроме 0 и 60, — это «нет соединения», а не «сертификату нельзя доверять»"; fi

        run_fake slow.test
        expect "сайт молчит (код 28)" "CRITICAL: slow.test has no HTTPS connection (curl code 28)" 2

        run_fake nodns.test
        expect "имя не нашлось (код 6)" "CRITICAL: nodns.test has no HTTPS connection (curl code 6)" 2

        run_fake notls.test
        expect "на порту не TLS (код 35)" "CRITICAL: notls.test has no HTTPS connection (curl code 35)" 2

        # max_wait из переменной
        SCRIPT=$(copy_with 's/^max_wait=.*/max_wait=3/')
        run_fake down.test
        if [ "$(count_lines "$CALLS")" -gt 0 ]; then
            if [[ "$(echo "$CALLS" | head -n 1)" =~ (--max-time|-m)[[:space:]=]*3([^0-9]|$) ]]; then ok "max_wait=3 → curl ждёт 3 секунды: время берётся из переменной"
            else bad "в копии с max_wait=3 curl вызван так: «$(show "$(echo "$CALLS" | head -n 1)")» — время ожидания должно браться из \$max_wait"; fi
        fi
        SCRIPT=./cert_check.sh

        # По-настоящему
        live_curl "$EXPIRED_SITE"
        if [ "$LIVE_CODE" -eq 60 ]; then
            run_real "$EXPIRED_SITE"
            expect "по-настоящему: $EXPIRED_SITE" "CRITICAL: $EXPIRED_SITE certificate is not trusted: $LIVE_REASON" 2
        else
            note "$EXPIRED_SITE сейчас отвечает не так, как ждём (код curl $LIVE_CODE, а не 60) — этот запуск пропускаю. Если повторяется — напиши мне"
        fi
        if [ "$FORM" == "2" ]; then
            live_curl api.telegram.org
            if [ "$LIVE_CODE" -eq 0 ]; then
                run_real api.telegram.org
                expect "по-настоящему: api.telegram.org" "OK: api.telegram.org certificate is trusted" 0
            else
                bad "сейчас не удаётся подключиться к https://api.telegram.org (код curl $LIVE_CODE) — проверь интернет и запусти проверку ещё раз"
            fi
        fi
    fi
fi

if run_step 3; then
    echo "Шаг 3. cert_check.sh — сколько дней осталось"
    if need_script 3; then
        if grep -Eq "^warning_days=[\"']?14[\"']?$" cert_check.sh; then ok "warning_days=14"
        else bad "строка должна быть ровно warning_days=14"; fi
        if grep -Eq "^critical_days=[\"']?7[\"']?$" cert_check.sh; then ok "critical_days=7"
        else bad "строка должна быть ровно critical_days=7"; fi
        make_certs

        run_fake ok.test
        expect_days ok.test 60 OK 0 "осталось 60 дней"
        if [ "$CODE" -eq 0 ] && [ -n "$ERR" ]; then bad "при OK в stderr что-то есть: «$(show "$ERR")» — ошибки openssl тоже в /dev/null"; fi
        check_ssl_flags ok.test

        run_fake soon.test
        expect_days soon.test 10 WARNING 1 "осталось 10 дней" "10 дней — меньше warning_days, но больше critical_days: WARNING и код 1"

        run_fake urgent.test
        expect_days urgent.test 3 CRITICAL 2 "осталось 3 дня" \
            "проверяй сначала critical_days, потом warning_days: 3 дня — это и меньше 14, но сначала — меньше 7"

        run_fake d15.test
        expect_days d15.test 15 OK 0 "граница: 15 дней — ещё OK"
        run_fake d14.test
        expect_days d14.test 14 WARNING 1 "граница: ровно 14 дней — уже WARNING" "«14 дней или меньше» — это -le, а не -lt"
        run_fake d8.test
        expect_days d8.test 8 WARNING 1 "граница: 8 дней — WARNING"
        run_fake d7.test
        expect_days d7.test 7 CRITICAL 2 "граница: ровно 7 дней — уже CRITICAL" "«7 дней или меньше» — это -le, а не -lt"
        run_fake d0.test
        expect_days d0.test 0 CRITICAL 2 "истекает меньше чем через сутки: 0 полных дней"

        run_fake nocert.test
        if [ "$OUT" == "UNKNOWN: could not read the certificate of nocert.test" ] && [ "$CODE" -eq 3 ]; then
            ok "curl прошёл, а сертификат прочитать не вышло — UNKNOWN, код 3"
            if [ -n "$ERR" ]; then note "при UNKNOWN в stderr: «$(show "$ERR")» — это ошибки openssl. Чище, если у обеих команд openssl будет 2>/dev/null"; fi
        else
            bad "сертификат прочитать не вышло: ждём «UNKNOWN: could not read the certificate of nocert.test» и код 3; сейчас «$(show "$OUT")», код $CODE"
            explain
            hint "проверь \$end сразу после openssl: пусто → UNKNOWN и exit 3, до того как считать дни"
        fi

        # Ошибки curl — шаг 3 не сломал шаг 2
        run_fake expired.test
        expect "просрочен — по-прежнему CRITICAL от curl" "CRITICAL: expired.test certificate is not trusted: SSL certificate OpenSSL verify result: certificate has expired (10)" 2
        if [ -n "$SSL_CALLS" ]; then note "при ошибке curl скрипт всё равно вызвал openssl — не ошибка, но после exit 2 он не нужен"; fi
        run_fake down.test
        expect "нет соединения — по-прежнему CRITICAL от curl" "CRITICAL: down.test has no HTTPS connection (curl code 7)" 2

        # Пороги из переменных
        SCRIPT=$(copy_with 's/^warning_days=.*/warning_days=40/; s/^critical_days=.*/critical_days=20/')
        run_fake d30.test
        expect_days d30.test 30 WARNING 1 "копия с warning_days=40: 30 дней — WARNING"
        if [[ "$OUT" == "OK: d30.test certificate expires in 30 days"* ]]; then hint "пороги в условиях — из \$warning_days и \$critical_days, а не числами"; fi
        run_fake d15.test
        expect_days d15.test 15 CRITICAL 2 "копия с critical_days=20: 15 дней — CRITICAL"
        if [[ "$OUT" == "OK: d15.test certificate expires in 15 days"* ]]; then hint "пороги в условиях — из \$warning_days и \$critical_days, а не числами"; fi
        SCRIPT=./cert_check.sh

        # Вход s_client
        STDIN_MODE=open
        run_fake ok.test
        STDIN_MODE=null
        if grep -qx 'STDIN_OPEN' "$TMP/ssl.log"; then
            bad "s_client ждёт ввода: когда скрипт запускают из терминала, он зависнет. Нужно </dev/null у openssl s_client"
        elif [ "$CODE" -eq 124 ]; then
            bad "скрипт завис, когда его вход открыт (как в терминале)"
        else
            ok "вход s_client закрыт — скрипт не ждёт ввода"
        fi

        # По-настоящему
        live_curl api.telegram.org
        if [ "$LIVE_CODE" -eq 0 ] && live_days api.telegram.org; then
            run_real api.telegram.org
            if [ "$LIVE_DAYS" -le 7 ]; then st=CRITICAL; c=2; elif [ "$LIVE_DAYS" -le 14 ]; then st=WARNING; c=1; else st=OK; c=0; fi
            expect "по-настоящему: api.telegram.org" "$st: api.telegram.org certificate expires in $LIVE_DAYS days ($LIVE_DATE)" "$c"
        else
            bad "сейчас не удаётся подключиться к https://api.telegram.org — проверь интернет и запусти проверку ещё раз"
        fi
        live_curl "$EXPIRED_SITE"
        if [ "$LIVE_CODE" -eq 60 ]; then
            run_real "$EXPIRED_SITE"
            expect "по-настоящему: $EXPIRED_SITE — по-прежнему CRITICAL от curl" "CRITICAL: $EXPIRED_SITE certificate is not trusted: $LIVE_REASON" 2
        else
            note "$EXPIRED_SITE сейчас отвечает не так, как ждём (код curl $LIVE_CODE, а не 60) — этот запуск пропускаю. Если повторяется — напиши мне"
        fi
    fi
fi

if run_step 4; then
    echo "Шаг 4. Git и README"
    for f in answers.txt cert_check.sh; do
        if git ls-files --error-unmatch "$f" > /dev/null 2>&1; then ok "$f добавлен в Git"
        else bad "$f не добавлен в Git (git add)"; fi
    done
    if grep -q '`day29/`' ../../README.md 2> /dev/null; then ok "в README есть строка для day29/"
    else bad "в README (корень репозитория) нет строки для \`day29/\` в таблице Structure"; fi
    if [ -n "$(git status --porcelain -- . ../../README.md 2> /dev/null)" ]; then
        bad "git status: в папке задачи или в README есть незакоммиченные изменения — $(git status --porcelain -- . ../../README.md | tr '\n' ' ')"
    else ok "git status: в папке задачи и README всё закоммичено"; fi
    if [ -n "$(git log --oneline origin/task46..HEAD 2> /dev/null)" ]; then
        note "есть коммиты, которых ещё нет на GitHub — git push"
    fi
fi

echo
echo "Итог: ✅ $PASS, ❌ $FAIL"
if [ "$FAIL" -eq 0 ]; then
    if [ "$STEP" == "all" ]; then echo "Все проверки прошли ✅"; else echo "Шаг $STEP пройден ✅"; fi
    exit 0
fi
exit 1
