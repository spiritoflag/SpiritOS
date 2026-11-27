#!/usr/bin/sh
# root=spiritlive:<label>: the root is put together by spirit-live-root.service.
case "${root:-}" in
    spiritlive:*)
        # shellcheck disable=SC2034  # both are read by dracut
        rootok=1
        root=spiritlive
        ;;
esac
