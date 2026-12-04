## 10. Performance & armadilhas → Charter Art. 8

O custo patológico mais comum continua o **round-trip de banco em laço** (N+1) — a
correção é **uma** query com `JOIN` no repositório PDO. Padrões a seguir:

- **`SELECT` só das colunas usadas** pelo `hydrate()` — nunca `SELECT *`.
- **Paginação** (`LIMIT`/`OFFSET`) em toda listagem de tamanho variável; **índice**
  nas colunas de `WHERE`/`ORDER BY`.
- **Grandes volumes:** `fetch()` linha a linha ou **generator (`yield`)** em vez de
  `fetchAll()`; `unset()` em variáveis grandes após uso.
- **Trabalho pesado** (import/export, e-mail, webhook) vai para **fila/job/cron**,
  não no request.
- **OPcache ligado em produção** (bundled desde 5.5; *preloading* é 7.4 — não existe).

**Ferramenta de medição idiomática:** `EXPLAIN` no banco **real** (não no SQLite de
teste) para plano de query; para CPU/memória do PHP, a série do **Xdebug compatível
com PHP 7.0 é a 2.5/2.6** (Xdebug 3 não suporta 7.0 — ⚠️ não confirmado) — profiler
via cachegrind; **Blackfire** e **Tideways/XHProf** tinham suporte à era
(⚠️ não confirmado). **Régua:** Charter Art. 8 (sem query em laço sobre volume
variável; otimização não óbvia cita a medição).

---

