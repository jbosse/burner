# One-off: give pre-recovery-feature characters a recovery phrase, delivered
# the same way new characters get theirs — a text from the HANDLER.
# Run with: mix run priv/repo/backfill_recovery.exs (idempotent)
# (in production, see "Deployment" in AGENTS.md)

import Ecto.Query
alias Burner.{Repo, Messaging}
alias Burner.Characters.Character

words = ~w(
  static ember signal ghost wire vault siren nova pulse cipher
  shadow relay copper night glass rook onyx drift echo flare
)

for character <- Repo.all(from c in Character, where: is_nil(c.recovery_code_hash)) do
  code = Enum.map_join(1..3, "-", fn _ -> Enum.random(words) end)
  hash = Base.encode16(:crypto.hash(:sha256, "burner-recovery:" <> code))

  Repo.update!(Ecto.Changeset.change(character, recovery_code_hash: hash))

  thread = Messaging.create_thread("THE AGENCY", [character.id])

  Messaging.post_message(
    thread,
    nil,
    "HANDLER",
    "Retroactive credentials, #{character.codename}. If you lose this phone, " <>
      "get to any browser and tell us: #{character.handle} / #{code}. " <>
      "Memorize it. We don't repeat ourselves."
  )

  IO.puts("backfilled #{character.handle}")
end
