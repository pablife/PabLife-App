-- =====================================================================
-- WhatsApp dos profissionais só para quem tem plano.
--
-- get_professional_whatsapp(p_professional_user_id) devolve o telefone do
-- profissional (id em tb_users) só quando quem pede:
--   * tem assinatura no período (status active ou cancelled, mesma regra
--     de get_user_subscription_access_info), ou
--   * é sócio (tb_lifetime_members), ou
--   * é profissional aprovado, ou admin.
-- Para os outros devolve null. O profissional também precisa estar
-- aprovado e ativo.
--
-- Não altera nenhum dado. A leitura direta de tb_users (que ainda mostra o
-- telefone) continua por enquanto, porque os apps antigos das lojas usam;
-- será fechada numa segunda etapa, quando a maioria tiver atualizado.
-- =====================================================================

create or replace function public.get_professional_whatsapp(
  p_professional_user_id uuid
)
returns text
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid   uuid := public.get_my_uid();
  v_phone text;
begin
  if v_uid is null or p_professional_user_id is null then
    return null;
  end if;

  if not (
       public.is_admin()
    or public.am_i_lifetime_member()
    or exists (
         select 1 from public.tb_professionals p
          where p.user_id = v_uid
            and p.deleted_at is null
            and p.validation_status = 'approved')
    or exists (
         select 1 from public.tb_user_subscriptions us
          where us.user_id = v_uid
            and us.status in ('active', 'cancelled')
            and us.start_date is not null
            and us.end_date is not null
            and now() between us.start_date and us.end_date)
  ) then
    return null;
  end if;

  select nullif(btrim(u.phone), '')
    into v_phone
    from public.tb_users u
    join public.tb_professionals p on p.user_id = u.id
   where u.id = p_professional_user_id
     and u.deleted_at is null
     and u.status = 'active'
     and p.deleted_at is null
     and p.validation_status = 'approved'
   limit 1;

  return v_phone;
end;
$$;

revoke all on function public.get_professional_whatsapp(uuid) from public, anon;
grant execute on function public.get_professional_whatsapp(uuid) to authenticated;
