#!/usr/bin/env bash
# Busca datos privados en un vault de Obsidian (texto y binarios). No cambia nada.
# Uso: DOMINIO=midominio.com USUARIO=pepe NOMBRE=Pepe ./buscar-datos-privados.sh ~/Notas
# Sin resultados = listo para enseñar o copiar.
set -u
V="${1:?Indica la carpeta del vault}"
pat='[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}'                      # correos
pat+='|\b(25[0-5]|2[0-4][0-9]|1?[0-9]?[0-9])(\.(25[0-5]|2[0-4][0-9]|1?[0-9]?[0-9])){3}\b'  # IPv4
pat+='|\b[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\b'    # UUID (IDs de cuentas, túneles)
pat+='|(password|passwd|contraseña|token|secret|api[_-]?key)\s*[:=]\s*\S{6,}'
pat+='|sk-ant-|ghp_|github_pat_|AKIA[0-9A-Z]{16}|BEGIN [A-Z ]*PRIVATE KEY'
for v in "${DOMINIO:-}" "${USUARIO:-}" "${NOMBRE:-}"; do [ -n "$v" ] && pat+="|$v"; done
grep -rnaiIE "$pat" "$V" --exclude-dir=.git \
  | grep -vE '\b(127\.0\.0\.1|0\.0\.0\.0|172\.17\.0\.[01]|10\.8\.0\.[01]|192\.168\.0\.X|192\.168\.0\.0)\b|correo@ejemplo\.com|midominio\.example|ejemplo\.com|@wg[0-9]|[a-z]:[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+' \
  | cut -c1-200
echo "Revisa también a mano las capturas (nombres, saludos, ubicación) y los metadatos de .docx y .pdf."
