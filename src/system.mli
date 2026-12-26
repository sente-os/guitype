(** What a system gives guitype besides its toolkit: fonts, settings, locale,
    programs, folders and notifications. A backend implements it for its system;
    [elsewhere/] stands in where there is none, so that tests run. *)

(** A typeface: the system's plain font, the plain font in italic, or its fixed
    font. *)
type face = Regular | Italic | Fixed

type font_height = { ascent : float; descent : float; capitals : float }

(** How a time of day is written: as the person's settings say, or always in
    twelve or in twenty-four hours. *)
type clock = System | Twelve_hours | Twenty_four_hours

(** A part of a written time: its hour, its minutes, or its AM or PM. *)
type part = Hour | Minute | Half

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

val font_height : float -> bool -> face -> font_height
(** [font_height size bold face] is how tall a line in [face] is, as the font
    itself says, in pixels. *)

val field_height : unit -> float
(** The height of the system's one-line text field, in ems. *)

val field_border : unit -> float
(** How thick the border of the system's text field is, in pixels. *)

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

val free_space : string -> int option
(** The bytes free on the disk that holds the path, if it can be told. *)

val installed : string -> bool
(** Whether the program that id names is on this computer. *)

val activate : string -> bool
(** [activate id] brings the running program [id] names to the front; [false] if
    none runs or it cannot be. *)

val start : string -> string list -> (unit, string) result
(** [start path arguments] launches the program at [path] with [arguments]. It
    is [Ok] too if the program runs already and takes one copy alone. *)

val send : string -> string -> Message.t -> (unit, string) result
(** [send id name fields] sends the message called [name] to the program [id]
    names, started first if none runs; its answers come back as
    {!Native.Received}. It blocks, and is called on a thread of its own. *)

val reply : string -> string -> Message.t -> (unit, string) result
(** [reply sender name fields] sends the message to the [sender] of a
    {!Native.received}. It blocks, as {!send} does. *)

(** A folder the system keeps for every program: its settings, its cache, its
    data, the system's shared data, and the person's home. *)
type folder = Settings | Cache | Data | System_data | Home

val find_folder : folder -> (string, string) result
(** The folder's path. Settings, Cache and Data are made if they are missing;
    the error says why the system has none. *)

val find_installation : unit -> (string, string) result
(** The folder the running program is installed in, with its package's files;
    the error says that it is not installed. *)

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

val command : string -> string
(** The key named so, held with the key the system's shortcuts are held with, as
    the system writes it: [command "Q"] is [Alt+Q] on Haiku. *)

val systems : string
(** The systems this backend is for, named for a person. *)

val log : Logs.level -> string -> unit
(** Writes the line to the system's log, at the level given. *)

val start_log : unit -> unit
(** From now on, each line in the system's log names the program, and a crash in
    native code writes its signal, its thread and the frames on its stack there,
    then ends as it would have. *)
