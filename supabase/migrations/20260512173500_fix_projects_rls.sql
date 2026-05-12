-- Fix projects RLS to explicitly define WITH CHECK for UPDATE
DROP POLICY IF EXISTS "own projects select" ON public.projects;
DROP POLICY IF EXISTS "own projects insert" ON public.projects;
DROP POLICY IF EXISTS "own projects update" ON public.projects;
DROP POLICY IF EXISTS "own projects delete" ON public.projects;

DROP POLICY IF EXISTS "projects select" ON public.projects;
DROP POLICY IF EXISTS "projects insert" ON public.projects;
DROP POLICY IF EXISTS "projects update" ON public.projects;
DROP POLICY IF EXISTS "projects delete" ON public.projects;

ALTER TABLE public.projects ENABLE ROW LEVEL SECURITY;

CREATE POLICY "projects select" ON public.projects FOR SELECT
USING (public.has_project_access(id, auth.uid()));

CREATE POLICY "projects insert" ON public.projects FOR INSERT
WITH CHECK (auth.uid() = user_id);

CREATE POLICY "projects update" ON public.projects FOR UPDATE
USING (public.can_edit_project(id, auth.uid()))
WITH CHECK (public.can_edit_project(id, auth.uid()));

CREATE POLICY "projects delete" ON public.projects FOR DELETE
USING (auth.uid() = user_id);
