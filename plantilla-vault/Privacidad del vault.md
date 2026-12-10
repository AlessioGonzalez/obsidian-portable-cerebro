# Privacidad del vault

El vault no guarda datos privados, para poder enseñarlo o copiarlo sin exponer nada.

## Marcadores
| En las notas | Significa |
|---|---|
| `midominio.example` | tu dominio real (p. ej. `nube.midominio.example`) |
| `192.168.0.X` | la IP de tu servidor o tu equipo |
| `usuario` | tu usuario de sistema y tu nombre |
| `correo@ejemplo.com` | correos reales |
| `ID-DE-…` | identificadores de cuentas, túneles o aplicaciones |
| `~` | tu carpeta personal |

## Dónde van los datos reales
Fuera del vault, en una carpeta solo tuya (por ejemplo `~/privado/`, con permisos 700): scripts, copias de configuración y capturas que muestren datos reales. La nota que los documenta dice dónde están.

Antes de cambiar nada, copia completa del vault fuera de él:

```bash
mkdir -p ~/privado && chmod 700 ~/privado
tar -czf ~/privado/vault-original-$(date +%Y%m%d).tar.gz -C ~ Notas
```

## Comprobación
```bash
DOMINIO=tudominio.com USUARIO=tuusuario NOMBRE=TuNombre ./buscar-datos-privados.sh ~/Notas
```
Sin resultados: listo. Revisa también a mano capturas, PDF y documentos de Word.
