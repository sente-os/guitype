(** The program's log, through {{:https://erratique.ch/software/logs}logs}: one
    line for each thing that happened, in the system's log, where a person finds
    them after the program has gone. On Haiku that is the system log,
    [/var/log/syslog], each line under the name of the thread that wrote it.
    Where guitype stands in for a system, to run tests, a line goes nowhere.

    A line reads [<level> <source>: <message>]. Every library that logs through
    [logs] lands there too, guitype on its source [guitype]. Levels mean one
    thing each: [Error] is a bug of ours, [Warning] something handled but
    degraded, [Info] what happened, and [Debug] how. A secret has no level: a
    password, a key or a token is never logged. *)

val setup :
  ?level:Logs.level option ->
  ?sources:(string * Logs.level option) list ->
  ?out:(string -> unit) ->
  unit ->
  unit
(** Installs the log, as the first thing a program does, before {!App.main}.
    [level] is every source's, [Info] by default, and [sources] sets the ones
    named apart. [out] receives each line, and is a test's way of keeping them;
    without it a line goes to the system's log.

    It turns on [Printexc.record_backtrace], so an exception no one catches is
    logged with where it was raised before the program ends. A crash in native
    code -- a segment violation, a bus error, an illegal instruction, a division
    by zero -- is logged as well, with its thread and the frames on its stack,
    each an image and the offset in it; the crash then goes on as the system has
    it end, to its debugger where there is one. *)
