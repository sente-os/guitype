type face = Regular | Italic | Fixed
type font_height = { ascent : float; descent : float; capitals : float }
type clock = System | Twelve_hours | Twenty_four_hours
type part = Hour | Minute | Half

type settings = {
  flag : string -> bool -> bool;
  set_flag : string -> bool -> (unit, string) result;
  text : string -> string -> string;
  set_text : string -> string -> (unit, string) result;
}

external font_size : unit -> float = "gui_font_size"

external text_width : string -> float -> bool -> face -> float
  = "gui_text_width"

external font_height : float -> bool -> face -> font_height = "gui_font_height"
external field_height : unit -> float = "gui_field_height"
external field_border : unit -> float = "gui_field_border"
external copy : string -> unit = "gui_clipboard_copy"
external flag : string -> bool -> bool = "gui_setting_get"
external set_flag : string -> bool -> (unit, string) result = "gui_setting_set"
external text : string -> string -> string = "gui_setting_get_text"

external set_text : string -> string -> (unit, string) result
  = "gui_setting_set_text"

let settings = { flag; set_flag; text; set_text }

external date : int64 -> string = "gui_locale_date"
external time : clock -> int64 -> string = "gui_locale_time"

external time_parts : clock -> int -> string * (part * int * int) list
  = "gui_locale_time_parts"

external month : int -> int -> string = "gui_locale_month"
external first_weekday : unit -> int = "gui_locale_first_weekday"
external weekday : int -> bool -> string = "gui_locale_weekday"
external country : unit -> string = "gui_locale_country"
external free_space : string -> int option = "gui_free_space"
external installed : string -> bool = "gui_program_installed"
external activate : string -> bool = "gui_program_activate"

external start : string -> string list -> (unit, string) result
  = "gui_program_start"

external send : string -> string -> Message.t -> (unit, string) result
  = "gui_message_send"

external reply : string -> string -> Message.t -> (unit, string) result
  = "gui_message_reply"

type folder = Settings | Cache | Data | System_data | Home

external find_folder : folder -> (string, string) result = "gui_folder_find"

external find_installation : unit -> (string, string) result
  = "gui_installation_find"

external move_to_trash : string -> (unit, string) result = "gui_trash_move"
external reveal : string -> (unit, string) result = "gui_tracker_show"

external notify : string -> string -> string -> string -> (unit, string) result
  = "gui_notification_show"

external add_sound : string -> string -> (unit, string) result = "gui_sound_add"
external play_sound : string -> (unit, string) result = "gui_sound_play"

let open_url url = start "/bin/open" [ url ]

external log : Logs.level -> string -> unit = "gui_log"
external start_log : unit -> unit = "gui_log_start"

let command key = "Alt+" ^ key
let systems = "Haiku"
