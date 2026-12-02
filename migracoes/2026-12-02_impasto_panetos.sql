-- Il Fortunato — Impasto: panetos de 150 g (pizza de Nutella)
-- Só acrescenta colunas; a app antiga continua a funcionar (valor 0 por omissão).
-- Já aplicada no Supabase a 02-dez-2026.

alter table impasto_lotes add column if not exists panetos int not null default 0;
alter table impasto_producoes add column if not exists panetos_previstos int not null default 0;
alter table impasto_producoes add column if not exists panetos_reaprov int not null default 0;
alter table impasto_producoes add column if not exists panetos_rendidos int;
alter table impasto_producoes add column if not exists panetos_sobra int;
