-- Il Fortunato — Guia de receitas para a equipa (sem preços) + fotos dos pratos
-- 1) guia_receitas(): devolve só o que a equipa precisa para preparar (nome, doses, ingredientes
--    com quantidades, modo de fazer, validade, conservação, foto). NUNCA devolve preços, custos,
--    margens, CMV nem fornecedores. É a única porta de entrada do guia: o ecrã do colaborador
--    não lê receitas/produtos diretamente.
-- 2) bucket público 'pratos' para as fotos (só quem é admin carrega/troca/apaga).

create or replace function public.guia_receitas()
returns jsonb
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(jsonb_agg(s.x order by s.x->>'grupo', s.x->>'nome'), '[]'::jsonb)
  from (
    select jsonb_build_object(
      'id', r.id,
      'nome', p.nome,
      'tipo', p.tipo,
      'grupo', coalesce(t.e->>'grupo', ''),
      'canal', coalesce(t.e->>'canal', 'loja'),
      'porcoes', coalesce((t.e->>'porcoes')::numeric, 1),
      'rendimento_g', r.rendimento_g,
      'foto', nullif(t.e->>'foto', ''),
      'modo_fazer', nullif(t.e->>'modoFazer', ''),
      'validade', nullif(t.e->>'validade', ''),
      'conservacao', nullif(t.e->>'conservacao', ''),
      'incompleta', exists (select 1 from receita_itens i where i.receita_id = r.id and i.quantidade_g <= 0.01),
      'ingredientes', (
        select coalesce(jsonb_agg(jsonb_build_object(
                 'nome', ip.nome,
                 'quantidade', i.quantidade_g,
                 'unidade', case
                   when exists (select 1 from receitas r2 join receita_itens i2 on i2.receita_id = r2.id
                                where r2.produto_id = ip.id and i2.quantidade_g > 0.01) then 'g'
                   when ip.embalagem_unidade = 'unidade' then 'un'
                   when ip.embalagem_unidade in ('ml', 'l') then 'ml'
                   else 'g' end,
                 'camada', coalesce((t.e->'camada'->>i.ordem)::int,
                   case when exists (select 1 from receitas r3 where r3.produto_id = ip.id) then 0 else 1 end)
               ) order by coalesce((t.e->'camada'->>i.ordem)::int,
                   case when exists (select 1 from receitas r3 where r3.produto_id = ip.id) then 0 else 1 end), i.ordem),
               '[]'::jsonb)
        from receita_itens i
        join produtos ip on ip.id = i.ingrediente_produto_id
        where i.receita_id = r.id and i.quantidade_g > 0.01
      )
    ) as x
    from receitas r
    join produtos p on p.id = r.produto_id
    cross join lateral (
      select case when left(btrim(coalesce(r.observacoes, '')), 1) = '{'
                  then r.observacoes::jsonb else '{}'::jsonb end as e
    ) t
    where exists (select 1 from receita_itens i where i.receita_id = r.id and i.quantidade_g > 0.01)
  ) s
  where auth.uid() is not null
$$;

revoke all on function public.guia_receitas() from public, anon;
grant execute on function public.guia_receitas() to authenticated;

-- Fotos dos pratos
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('pratos', 'pratos', true, 2097152, array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do nothing;

drop policy if exists "admin carrega fotos dos pratos" on storage.objects;
drop policy if exists "admin troca fotos dos pratos" on storage.objects;
drop policy if exists "admin apaga fotos dos pratos" on storage.objects;
create policy "admin carrega fotos dos pratos" on storage.objects for insert to authenticated
  with check (bucket_id = 'pratos' and public.eh_admin());
create policy "admin troca fotos dos pratos" on storage.objects for update to authenticated
  using (bucket_id = 'pratos' and public.eh_admin());
create policy "admin apaga fotos dos pratos" on storage.objects for delete to authenticated
  using (bucket_id = 'pratos' and public.eh_admin());
