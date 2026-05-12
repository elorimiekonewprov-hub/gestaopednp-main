-- Members table
CREATE TABLE public.project_members (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  project_id uuid NOT NULL REFERENCES public.projects(id) ON DELETE CASCADE,
  user_id uuid NOT NULL,
  email text NOT NULL,
  role text NOT NULL DEFAULT 'viewer' CHECK (role IN ('viewer','editor')),
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(project_id, user_id)
);

ALTER TABLE public.project_members ENABLE ROW LEVEL SECURITY;

-- Helper: does the current user have access to a project (owner or member)?
CREATE OR REPLACE FUNCTION public.has_project_access(_project_id uuid, _user_id uuid)
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.projects p WHERE p.id = _project_id AND p.user_id = _user_id
  ) OR EXISTS (
    SELECT 1 FROM public.project_members m WHERE m.project_id = _project_id AND m.user_id = _user_id
  );
$$;

CREATE OR REPLACE FUNCTION public.can_edit_project(_project_id uuid, _user_id uuid)
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.projects p WHERE p.id = _project_id AND p.user_id = _user_id
  ) OR EXISTS (
    SELECT 1 FROM public.project_members m
    WHERE m.project_id = _project_id AND m.user_id = _user_id AND m.role = 'editor'
  );
$$;

-- Replace projects RLS
DROP POLICY IF EXISTS "own projects select" ON public.projects;
DROP POLICY IF EXISTS "own projects update" ON public.projects;
DROP POLICY IF EXISTS "own projects delete" ON public.projects;
DROP POLICY IF EXISTS "own projects insert" ON public.projects;

CREATE POLICY "projects select" ON public.projects FOR SELECT
USING (public.has_project_access(id, auth.uid()));

CREATE POLICY "projects insert" ON public.projects FOR INSERT
WITH CHECK (auth.uid() = user_id);

CREATE POLICY "projects update" ON public.projects FOR UPDATE
USING (public.can_edit_project(id, auth.uid()));

CREATE POLICY "projects delete" ON public.projects FOR DELETE
USING (auth.uid() = user_id);

-- Replace phases RLS
DROP POLICY IF EXISTS "own phases select" ON public.phases;
DROP POLICY IF EXISTS "own phases insert" ON public.phases;
DROP POLICY IF EXISTS "own phases update" ON public.phases;
DROP POLICY IF EXISTS "own phases delete" ON public.phases;

CREATE POLICY "phases select" ON public.phases FOR SELECT
USING (public.has_project_access(project_id, auth.uid()));
CREATE POLICY "phases insert" ON public.phases FOR INSERT
WITH CHECK (public.can_edit_project(project_id, auth.uid()));
CREATE POLICY "phases update" ON public.phases FOR UPDATE
USING (public.can_edit_project(project_id, auth.uid()));
CREATE POLICY "phases delete" ON public.phases FOR DELETE
USING (public.can_edit_project(project_id, auth.uid()));

-- Replace actions RLS
DROP POLICY IF EXISTS "own actions select" ON public.actions;
DROP POLICY IF EXISTS "own actions insert" ON public.actions;
DROP POLICY IF EXISTS "own actions update" ON public.actions;
DROP POLICY IF EXISTS "own actions delete" ON public.actions;

CREATE POLICY "actions select" ON public.actions FOR SELECT
USING (EXISTS (SELECT 1 FROM public.phases ph WHERE ph.id = actions.phase_id AND public.has_project_access(ph.project_id, auth.uid())));
CREATE POLICY "actions insert" ON public.actions FOR INSERT
WITH CHECK (EXISTS (SELECT 1 FROM public.phases ph WHERE ph.id = actions.phase_id AND public.can_edit_project(ph.project_id, auth.uid())));
CREATE POLICY "actions update" ON public.actions FOR UPDATE
USING (EXISTS (SELECT 1 FROM public.phases ph WHERE ph.id = actions.phase_id AND public.can_edit_project(ph.project_id, auth.uid())));
CREATE POLICY "actions delete" ON public.actions FOR DELETE
USING (EXISTS (SELECT 1 FROM public.phases ph WHERE ph.id = actions.phase_id AND public.can_edit_project(ph.project_id, auth.uid())));

-- project_members policies
CREATE POLICY "members select" ON public.project_members FOR SELECT
USING (
  user_id = auth.uid()
  OR EXISTS (SELECT 1 FROM public.projects p WHERE p.id = project_id AND p.user_id = auth.uid())
);
CREATE POLICY "members insert by owner" ON public.project_members FOR INSERT
WITH CHECK (EXISTS (SELECT 1 FROM public.projects p WHERE p.id = project_id AND p.user_id = auth.uid()));
CREATE POLICY "members update by owner" ON public.project_members FOR UPDATE
USING (EXISTS (SELECT 1 FROM public.projects p WHERE p.id = project_id AND p.user_id = auth.uid()));
CREATE POLICY "members delete by owner or self" ON public.project_members FOR DELETE
USING (
  user_id = auth.uid()
  OR EXISTS (SELECT 1 FROM public.projects p WHERE p.id = project_id AND p.user_id = auth.uid())
);

-- Auto-add member when inserted by email: lookup user_id from auth.users
CREATE OR REPLACE FUNCTION public.resolve_member_user_id()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public
AS $$
DECLARE u uuid;
BEGIN
  IF NEW.user_id IS NULL OR NEW.user_id = '00000000-0000-0000-0000-000000000000' THEN
    SELECT id INTO u FROM auth.users WHERE lower(email) = lower(NEW.email) LIMIT 1;
    IF u IS NULL THEN
      RAISE EXCEPTION 'Usuário com e-mail % não encontrado. Peça para a pessoa criar conta primeiro.', NEW.email;
    END IF;
    NEW.user_id := u;
  END IF;
  RETURN NEW;
END $$;

CREATE TRIGGER trg_resolve_member_user_id
BEFORE INSERT ON public.project_members
FOR EACH ROW EXECUTE FUNCTION public.resolve_member_user_id();