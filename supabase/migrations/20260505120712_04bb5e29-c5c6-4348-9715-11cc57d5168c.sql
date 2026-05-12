REVOKE EXECUTE ON FUNCTION public.has_project_access(uuid, uuid) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.can_edit_project(uuid, uuid) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.resolve_member_user_id() FROM PUBLIC, anon, authenticated;