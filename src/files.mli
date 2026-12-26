(** The person's folders, and what a file manager does with a file. *)

type error = [ `Storage of string ]

val error_to_string : error -> string
(** The error, in a sentence. *)

(** A folder the system keeps for every program: its settings, its cache, its
    data, the system's shared data, and the person's home. *)
type folder = Settings | Cache | Data | System_data | Home

val free_space : string -> int option
(** [free_space path] is how many bytes are free on the disk that holds [path],
    as a program that is to write a large file asks first; [None] where it
    cannot be told, as when [path] does not exist. *)

val folder : folder -> (string, [> error ]) result
(** The folder's path. Settings, Cache and Data are made if they are missing,
    which fails where the person's home cannot be written. *)

val installation : unit -> (string, [> error ]) result
(** The folder the program is installed in, which its own files are found from,
    as [data/Ditty/Visuals] on Haiku: the system's or the person's own,
    whichever its package went to. An error if the program is not installed, as
    when it runs from where it was built. *)

val trash : string -> (unit, [> error ]) result
(** Moves the file or folder to the Trash. *)

val reveal : string -> (unit, [> error ]) result
(** Shows the file in the file manager, selected. *)
