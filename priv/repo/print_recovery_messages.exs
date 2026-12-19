# Admin utility: print each character's HANDLER credential message so an
# operator can hand a locked-out player their recovery phrase.
# Run with: mix run priv/repo/print_recovery_messages.exs
# (in production, see "Deployment" in AGENTS.md)

import Ecto.Query
alias Burner.Repo

Repo.all(
  from m in Burner.Messaging.Message,
    where: m.sender_name == "HANDLER",
    order_by: m.id,
    select: m.body
)
|> Enum.each(&IO.puts/1)
