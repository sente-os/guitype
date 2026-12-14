(** What a system gives guitype besides its toolkit: fonts, settings, locale,
    programs, downloads, folders and notifications. A backend implements it for
    its system; [elsewhere/] stands in where there is none, so that tests run.
*)

(** A typeface: the system's plain font, the plain font in italic, or its fixed
    font. *)
type face = Regular | Italic | Fixed

(** How a time of day is written: as the person's settings say, or always in
    twelve or in twenty-four hours. *)
type clock = System | Twelve_hours | Twenty_four_hours

(** A part of a written time: its hour, its minutes, or its AM or PM. *)
type part = Hour | Minute | Half

(** How a download ended that did not fail: the whole file was written, or the
    server has no such file. *)
type outcome = Fetched | Not_found

type settings = {
  flag : string -> bool -> bool;
      (** [flag name default] is the flag kept under [name], or [default] if
          there is none or it cannot be read. *)
  set_flag : string -> bool -> (unit, string) result;
      (** [set_flag name value] keeps [value] under [name] before it returns,
          the file written whole or not at all; [Error] says why it could not
          be. *)
  text : string -> string -> string;
      (** [text name default] is the text kept under [name], or [default]. *)
  set_text : string -> string -> (unit, string) result;
      (** [set_text name value] keeps [value] under [name], as [set_flag] does.
      *)
}
(** The program's settings, kept in one file of its own in the person's settings
    folder. A name holds a flag or a text, never both. *)

val font_size : unit -> float
(** The size of the system's plain font, in pixels: an em. *)

val text_width : string -> float -> bool -> face -> float
(** [text_width text size bold face] is how many pixels [text] takes across,
    written in [face] at [size] pixels, bold if [bold]. *)

val field_height : unit -> float
(** The height of the system's one-line text field, in ems. *)

val copy : string -> unit
(** Puts the text on the clipboard as plain text, in place of what was there. *)

val settings : settings
(** The settings of the program {!Toolkit.start} started, named by its [about].
*)

val date : int64 -> string
(** [date seconds] is the date of the instant [seconds] after 1970 UTC, in the
    local time zone, in the medium form the person's locale writes. It is [""]
    if it cannot be written. *)

val time : clock -> int64 -> string
(** [time clock seconds] is the time of day of the instant [seconds] after 1970
    UTC, in hours and minutes in the local time zone, as [clock] writes it. It
    is [""] if it cannot be written. *)

val time_parts : clock -> int -> string * (part * int * int) list
(** [time_parts clock minutes] writes the time [minutes] after midnight as
    {!time} does, with where each part of it is: its first byte and the byte
    after its last, from the left. A twelve-hour clock has a [Half]. *)

val month : int -> int -> string
(** [month year month] names the month, 1 to 12, of [year], as a calendar heads
    it: [December 2026]. *)

val first_weekday : unit -> int
(** The day a week starts on in the person's locale: 1 for Monday to 7 for
    Sunday. *)

val weekday : int -> bool -> string
(** [weekday day full] names [day], 1 for Monday to 7 for Sunday: in full if
    [full], or as short as a calendar's column heads it. It is [""] if it cannot
    be named. *)

val country : unit -> string
(** The person's country, as its ISO 3166 code, or [""] if it is not known. *)

val activate : string -> bool
(** [activate signature] brings the running program of that signature to the
    front; [false] if none runs or it cannot be. *)

val start : string -> string list -> (unit, string) result
(** [start path arguments] launches the program at [path] with [arguments]. It
    is [Ok] too if the program runs already and takes one copy alone. *)

val begin_download : unit -> int
(** A download's number, new, for {!download} and {!cancel_download}. *)

val cancel_download : int -> unit
(** Stops the download of that number soon, from any thread; nothing if it has
    ended or there is none. *)

val download : int -> string -> string -> int -> (outcome, string) result
(** [download number url path seconds] fetches [url] into the file [path],
    following redirections, and returns when it has. The file is written whole
    or not at all. It gives up after [seconds] in all, or once the download is
    cancelled. A server's 404 or 410 is [Not_found]; any other failure is
    [Error]. It blocks, and is called on a thread of its own. *)

(** A folder the system keeps for every program: its settings, its cache, its
    data, the system's shared data, and the person's home. *)
type folder = Settings | Cache | Data | System_data | Home

val find_folder : folder -> string
(** The folder's path. Settings, Cache and Data are made if they are missing. *)

val move_to_trash : string -> (unit, string) result
(** Moves the file or folder to the Trash, where the file manager can put it
    back. *)

val reveal : string -> (unit, string) result
(** Shows the file in the file manager's window of its folder, selected. *)

val notify : string -> string -> string -> string -> (unit, string) result
(** [notify id title text opens] shows [text] under [title] beside the desktop.
    A later notification of the same [id] replaces it; clicking it opens the
    file or program [opens]. An empty [id] or [opens] is none. *)

val add_sound : string -> string -> (unit, string) result
(** [add_sound name file] lists the sound event [name] among the system's, with
    [file] as its sound unless one is set already. *)

val play_sound : string -> (unit, string) result
(** Plays the sound event's file, if it has one, without waiting for it. *)

val open_url : string -> (unit, string) result
(** Opens the URL in the program the person prefers for it. *)

val log : Logs.level -> string -> unit
(** Writes the line to the system's log, at the level given. *)

val start_log : unit -> unit
(** From now on, each line in the system's log names the program, and a crash in
    native code writes its signal, its thread and the frames on its stack there,
    then ends as it would have. *)
