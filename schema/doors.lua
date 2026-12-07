cfg = cfg or {}

settings.define("settings.casino.doors", {
    group   = "casinos",
    label   = "Lock The Casinos' Doors",
    help    = "Locks the casino buildings' staff doors to the casino's job, through ox_doorlock. Front doors, reception, cashier and restrooms stay unlocked; offices, staff rooms and service doors lock to the job; the vault opens from its boss grade. A door you change in /doorlock afterwards is never changed back. Off: no door is made, and the ones already made are unlocked and taken off the job: they stay in ox_doorlock as open doors with no prompt, which only an admin can lock.",
    type    = "boolean",
    default = true,
})
