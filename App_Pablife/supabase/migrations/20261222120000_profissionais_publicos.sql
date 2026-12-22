-- =====================================================================
-- Link público dos profissionais (app.pablife.com.br/profissionais).
--
-- public_professionals() devolve, para quem ainda não tem conta, só os
-- dados públicos do perfil dos profissionais aprovados e ativos: nome,
-- foto, área, conselho (CRP/CRN), temas, descrição e o próximo horário
-- livre nas próximas duas semanas.
--
-- NÃO devolve telefone, e-mail, CPF nem nada da conta. Ficam de fora
-- quem ocultou o perfil (low_profile), quem não está aprovado, contas
-- apagadas ou inativas.
--
-- Não altera nenhum dado e não muda as regras de leitura das tabelas
-- (o visitante continua sem acesso direto a tb_users e tb_professionals).
-- =====================================================================

create or replace function public.public_professionals()
returns table (
  professional_id uuid,
  full_name text,
  image_url text,
  professional_type text,
  description text,
  topics text[],
  council_number text,
  council_region text,
  next_slot_at timestamptz
)
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  with pros as (
    select p.id, p.type, p.description, p.topics,
           p.council_number, p.council_region,
           u.full_name, u.image_url
      from public.tb_professionals p
      join public.tb_users u on u.id = p.user_id
     where p.deleted_at is null
       and p.validation_status = 'approved'
       and coalesce(p.visibility_status, '') <> 'low_profile'
       and u.deleted_at is null
       and u.status = 'active'
  ),
  slots as (
    select s.professional_id, min(s.slot_start_at) as next_slot_at
      from public.vw_professional_available_appointment_slots s
     where s.professional_id in (select id from pros)
       and s.slot_date <= current_date + 14
       and s.slot_start_at > now()
       and not s.is_my_appointment
     group by s.professional_id
  )
  select pr.id,
         pr.full_name::text,
         pr.image_url::text,
         pr.type::text,
         pr.description,
         pr.topics::text[],
         pr.council_number,
         pr.council_region,
         sl.next_slot_at
    from pros pr
    left join slots sl on sl.professional_id = pr.id
   order by sl.next_slot_at nulls last, pr.full_name;
$$;

revoke all on function public.public_professionals() from public;
grant execute on function public.public_professionals() to anon, authenticated;
