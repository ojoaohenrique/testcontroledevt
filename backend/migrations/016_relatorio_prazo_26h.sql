-- ================================================================
-- GML - RELATÓRIO DIÁRIO: PRAZO DE EDIÇÃO PASSA PARA 26 HORAS (016)
-- Rodar UMA vez no Supabase: SQL Editor > New query > colar > Run.
-- Precisa do 015 já aplicado. Pode ser rodado mais de uma vez.
--
-- Quem criou o relatório pode editá-lo por até 26 horas depois de
-- criado. Excluir continua permitido só a quem criou.
-- ================================================================

BEGIN;

CREATE OR REPLACE FUNCTION public.gml_relatorio_editavel(rel_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT public.gml_autorizado() AND EXISTS (
        SELECT 1 FROM public.relatorios_diarios r
        WHERE r.id = rel_id
          AND r.criado_por = auth.uid()
          AND r.created_at > now() - interval '26 hours'
    );
$$;

DROP POLICY IF EXISTS "relatorio editar (dono, 2 horas)" ON public.relatorios_diarios;
DROP POLICY IF EXISTS "relatorio editar (dono, 26 horas)" ON public.relatorios_diarios;

CREATE POLICY "relatorio editar (dono, 26 horas)" ON public.relatorios_diarios
    FOR UPDATE TO authenticated
    USING (
        public.gml_autorizado()
        AND criado_por = auth.uid()
        AND created_at > now() - interval '26 hours'
    )
    WITH CHECK (public.gml_autorizado() AND criado_por = auth.uid());

NOTIFY pgrst, 'reload schema';

COMMIT;
