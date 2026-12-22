-- =====================================================================
-- Horários livres para o link público (app.pablife.com.br/profissionais).
--
-- public_professional_slots(profissional) devolve, para quem ainda não
-- tem conta, só a data e a hora dos horários LIVRES dos próximos 60 dias
-- de um profissional aprovado e visível. Horários já marcados não
-- aparecem e nada sobre pacientes é devolvido.
--
-- Não altera nenhum dado. Marcar a consulta continua exigindo conta e
-- plano ativo, como hoje.
-- =====================================================================

create or replace function public.public_professional_slots(p_professional_id uuid)
returns table (
  appointment_time_id uuid,
  appointment_recurrence_rule_id uuid,
  professional_id uuid,
  slot_start_at timestamptz,
  slot_finish_at timestamptz,
  timezone text
)
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select s.appointment_time_id,
         s.appointment_recurrence_rule_id,
         s.professional_id,
         s.slot_start_at,
         s.slot_finish_at,
         s.timezone::text
    from public.vw_professional_available_appointment_slots s
   where s.professional_id = p_professional_id
     and exists (
       select 1
         from public.tb_professionals p
         join public.tb_users u on u.id = p.user_id
        where p.id = p_professional_id
          and p.deleted_at is null
          and p.validation_status = 'approved'
          and coalesce(p.visibility_status, '') <> 'low_profile'
          and u.deleted_at is null
          and u.status = 'active'
     )
     and s.slot_date between current_date and current_date + 60
     and s.slot_start_at > now()
     and not s.is_my_appointment
   order by s.slot_start_at;
$$;

revoke all on function public.public_professional_slots(uuid) from public;
grant execute on function public.public_professional_slots(uuid) to anon, authenticated;
