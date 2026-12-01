-- ================================================================
-- GML - RELATÓRIO DIÁRIO: PRAZO DE 2 HORAS E DONO (015)
-- Rodar UMA vez no Supabase: SQL Editor > New query > colar > Run.
-- Precisa ser rodado DEPOIS do 013 (lista gml_acesso).
-- Se o 013 for rodado de novo, rode este 015 outra vez em seguida.
--
-- REGRAS
--   * Todo usuário autorizado pode VER todos os relatórios.
--   * Cada relatório guarda quem o criou (coluna criado_por).
--   * EDITAR: só quem criou, e só até 2 horas depois de criado.
--     Depois disso o relatório fica fechado.
--   * EXCLUIR: só quem criou.
--   * As atividades (relatorio_diario_itens) seguem a mesma regra
--     do relatório a que pertencem.
--
-- Relatórios antigos (criados antes deste script) não têm dono
-- registrado: ficam fechados e só podem ser excluídos pelo painel
-- do Supabase.
--
-- Não apaga nenhum dado. Pode ser rodado mais de uma vez.
-- ================================================================

BEGIN;

-- ---------------------------------------------------------------
-- 1. Coluna "criado_por"
-- ---------------------------------------------------------------
ALTER TABLE public.relatorios_diarios
    ADD COLUMN IF NOT EXISTS criado_por UUID DEFAULT auth.uid()
    REFERENCES auth.users (id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS idx_relatorios_diarios_criado_por
    ON public.relatorios_diarios (criado_por);

-- Dono e hora de criação são definidos pelo banco e não podem ser
-- alterados pelo site (impede "reabrir" o relatório trocando a hora).
CREATE OR REPLACE FUNCTION public.gml_relatorio_protege_dono()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = public
AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        NEW.criado_por := auth.uid();
        NEW.created_at := now();
    ELSE
        NEW.criado_por := OLD.criado_por;
        NEW.created_at := OLD.created_at;
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_relatorio_protege_dono ON public.relatorios_diarios;
CREATE TRIGGER trg_relatorio_protege_dono
    BEFORE INSERT OR UPDATE ON public.relatorios_diarios
    FOR EACH ROW EXECUTE FUNCTION public.gml_relatorio_protege_dono();

-- ---------------------------------------------------------------
-- 2. "Este relatório ainda pode ser editado pelo usuário logado?"
-- ---------------------------------------------------------------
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
          AND r.created_at > now() - interval '2 hours'
    );
$$;

REVOKE ALL ON FUNCTION public.gml_relatorio_editavel(UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.gml_relatorio_editavel(UUID) TO authenticated;

-- ---------------------------------------------------------------
-- 3. Regras da tabela relatorios_diarios
-- ---------------------------------------------------------------
DO $$
DECLARE regra RECORD;
BEGIN
    FOR regra IN
        SELECT policyname FROM pg_policies
        WHERE schemaname = 'public' AND tablename = 'relatorios_diarios'
    LOOP
        EXECUTE format('DROP POLICY %I ON public.relatorios_diarios', regra.policyname);
    END LOOP;
END $$;

CREATE POLICY "relatorio ver" ON public.relatorios_diarios
    FOR SELECT TO authenticated
    USING (public.gml_autorizado());

CREATE POLICY "relatorio criar" ON public.relatorios_diarios
    FOR INSERT TO authenticated
    WITH CHECK (public.gml_autorizado());

CREATE POLICY "relatorio editar (dono, 2 horas)" ON public.relatorios_diarios
    FOR UPDATE TO authenticated
    USING (
        public.gml_autorizado()
        AND criado_por = auth.uid()
        AND created_at > now() - interval '2 hours'
    )
    WITH CHECK (public.gml_autorizado() AND criado_por = auth.uid());

CREATE POLICY "relatorio excluir (dono)" ON public.relatorios_diarios
    FOR DELETE TO authenticated
    USING (public.gml_autorizado() AND criado_por = auth.uid());

-- ---------------------------------------------------------------
-- 4. Regras das atividades (relatorio_diario_itens)
--    (ao excluir o relatório, as atividades saem junto automaticamente)
-- ---------------------------------------------------------------
DO $$
DECLARE regra RECORD;
BEGIN
    FOR regra IN
        SELECT policyname FROM pg_policies
        WHERE schemaname = 'public' AND tablename = 'relatorio_diario_itens'
    LOOP
        EXECUTE format('DROP POLICY %I ON public.relatorio_diario_itens', regra.policyname);
    END LOOP;
END $$;

CREATE POLICY "itens ver" ON public.relatorio_diario_itens
    FOR SELECT TO authenticated
    USING (public.gml_autorizado());

CREATE POLICY "itens criar" ON public.relatorio_diario_itens
    FOR INSERT TO authenticated
    WITH CHECK (public.gml_relatorio_editavel(relatorio_diario_id));

CREATE POLICY "itens editar" ON public.relatorio_diario_itens
    FOR UPDATE TO authenticated
    USING (public.gml_relatorio_editavel(relatorio_diario_id))
    WITH CHECK (public.gml_relatorio_editavel(relatorio_diario_id));

CREATE POLICY "itens excluir" ON public.relatorio_diario_itens
    FOR DELETE TO authenticated
    USING (public.gml_relatorio_editavel(relatorio_diario_id));

NOTIFY pgrst, 'reload schema';

COMMIT;
