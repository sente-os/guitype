# Coverage

What guitype offers of Haiku's API. **Partial**: the common cases. **Not planned**: OCaml, Eio or another library does it.

## Windows and views

| Haiku | guitype | State |
|---|---|---|
| `BWindow` | `Window` | partial |
| Shortcuts, `BMessageFilter` | `Window` (`shortcuts`) | done |
| `BWindow`, floating launcher | `Palette` | done |
| `BWindow`, under a Deskbar item | `Popover`, `App.on_tray` | done |
| `BWindow`, as auto-completion's list, or with the keyboard | `Dropdown` | done |
| `BView::MakeFocus` | `View.focus` | done |
| `BView::SetViewColor`, for a part of a window | `Tinted` | partial |
| `BWindow::WindowActivated` | `Window` (`on_active`) | done |
| `BAlert`, `BFilePanel`, as a window's own | `Dialog.alert`, `View.asking` | done |
| `BView`, custom drawing | `Canvas`, `Backdrop`, `Empty` | done |
| `BView::DragMessage`, within a program | `Canvas` (`carries`, `on_carried`) | partial |
| `BWindow::MoveTo`, as it opens | `Window` (`at`) | done |
| `BShape`, `BPicture`, `BGradient`, `BPolygon` | `Canvas` | partial |
| `BView`, pixel drawing | `Pixel_canvas` | partial |
| `BView`, showing another program's drawing | `Live_view` | partial |
| `BWindow`, skinned | `Skin_window` | partial |
| `BScreen` | | not yet |
| `BAlert` | `Dialog.alert`, `Dialog.tell` | done |
| `BToolTip` | `Canvas` (`tip`) | partial |
| `BCursor` | `Live_view` (`cursor`) | partial |
| `BDragger`, `BShelf` | | not yet |
| `BPrintJob` | | not yet |
| `BFont` | `Label`, `Heading`, `Title`, `Tile.Name`, `Navigator.Place` | partial |

## Controls

| Haiku | guitype | State |
|---|---|---|
| `BButton` | `Button` | done |
| `BCheckBox` | `Checkbox` | done |
| `BRadioButton` | | not yet |
| `BTextControl` | `Text_field` | done |
| `BTextControl`, for searching | `Search`; `Search_field`, drawn into another control | done |
| `BTextControl`, over what it finds | `Search_panel`, `Search_bar` | done |
| `BTextView`, read-only | `Paragraph` | done |
| `BTextView`, editable | `Text_area` | done |
| `BStringView` | `Label`, `Heading`, `Title` | done |
| `BStatusBar` | `Progress` | done |
| `BSlider` | `Slider` | done |
| `BButton`, as MediaPlayer's transport | `Media_buttons` | done |
| `BSpinner`, `BDecimalSpinner` | | not yet |
| `BColorControl` | | not yet |
| `BMenuField`, `BOptionPopUp` | `Choice` | done |
| `BPictureButton` | | not yet |
| `BIconUtils`, `BNodeInfo::GetTrackerIcon`, `BMimeType::GetIcon` | `Icon` | done |
| `BBitmap`, made in code | `Picture` | done |
| `BBitmap`, drawn in | `Canvas` | done |
| `BBitmap`, from a file | `Canvas` | done |

## Lists and tables

| Haiku | guitype | State |
|---|---|---|
| `BListView`, `BListItem` | `Sidebar`, `List_view` | partial |
| `BOutlineListView` | | not yet |
| `BColumnListView` | `Table` | partial |

## Menus

| Haiku | guitype | State |
|---|---|---|
| `BMenuBar`, `BMenu`, `BMenuItem`, `BSeparatorItem` | `App.run`, `Menu`, `Menu.Item`, `Menu.Separator`, `Menu.Choice` | partial |
| `BPopUpMenu` | `Dialog.menu` | done |

## Layout

| Haiku | guitype | State |
|---|---|---|
| `BGroupLayout`, `BGroupView` | `Column`, `Row`, `Wrap` | done |
| `BSpaceLayoutItem` | `Glue` | done |
| `BView::SetExplicitSize`, `BView::SetExplicitAlignment` | `Frame` | done |
| `BGridLayout`, `BGridView` | `Details`, `Details.Item`, `Details.Control` | partial |
| `BCardLayout`, `BCardView` | `Pages` | done |
| `BTabView`, `BTab` | `Tabs`, `Tabs.Tab` | done |
| `BScrollView`, `BScrollBar` | `Scroll` | done |
| `BSplitView` | `Split` | partial |
| `BBox` | | not yet |
| `BSeparatorView` | `Separator` | done |
| `BLayoutBuilder` | | not planned |

## Application Kit

| Haiku | guitype | State |
|---|---|---|
| `BApplication` | `App.main`, `App.run`, `App.quit`, `App.error_to_string` | done |
| `B_SILENT_RELAUNCH` | `App.on_reopen` | done |
| `B_QUIT_REQUESTED`, settings | `App.on_settings`, `App.on_quit` | done |
| `BDeskbar` | `Guitype_haiku.Deskbar.add`, `Guitype_haiku.Deskbar.remove`, `Guitype_haiku.Deskbar.frame` | partial |
| Settings files | `Setting.flag`, `Setting.text`, `Setting.number`, `Setting.int`, `Setting.value`, `Setting.error_to_string` | partial |
| `BAboutWindow` | `App.run` (`about`) | done |
| `BLooper`, `BHandler`, `BMessage` | `App.fork` | done |
| `BRoster` | `Program.start`, `Program.installed`, `Program.activate`, `Program.open_url`, `Program.error_to_string` | partial |
| `BMessenger`, messages between programs | `Program.send`, `Program.reply`, `Program.on_message`, `Program.id`, `Program.delivery_to_string` | partial |
| `BClipboard` | `Clipboard.copy` | partial |
| Dropped files, `RefsReceived`, `ArgvReceived` | `Window`, `App.on_open` | done |
| `BNotification` | `Notification.show`, `Notification.error_to_string` | partial |
| `BKeyStore`, `BKey`, `BPasswordKey` | `Guitype_haiku.Keystore.keyrings`, `Guitype_haiku.Keystore.keys`, `Guitype_haiku.Keystore.add`, `Guitype_haiku.Keystore.remove`, `Guitype_haiku.Keystore.applications`, `Guitype_haiku.Keystore.remove_application`, `Guitype_haiku.Keystore.error_to_string` | partial |
| `BMessageRunner` | | not planned |

## Storage Kit

| Haiku | guitype | State |
|---|---|---|
| `BFilePanel` | `Dialog.open_files`, `Dialog.choose_folder`, `Dialog.save_file` | done |
| `BNode` attributes | `Guitype_haiku.Attribute.read`, `Guitype_haiku.Attribute.write`, `Guitype_haiku.Attribute.remove`, `Guitype_haiku.Attribute.copy`, `Guitype_haiku.error_to_string` | partial |
| `BMimeType`, `BNodeInfo` | `Guitype_haiku.File_type.install`, `Guitype_haiku.File_type.claim`, `Guitype_haiku.File_type.opener`, `Guitype_haiku.File_type.set_opener`, `Guitype_haiku.File_type.of_file`, `Guitype_haiku.File_type.set` | partial |
| Thumbnails | `Guitype_haiku.Thumbnail.set`, `Guitype_haiku.Thumbnail.valid` | done |
| `fs_create_index` | `Guitype_haiku.File_type.install` | done |
| `BAppFileInfo` | `Guitype_haiku.App_file.set_signature`, `Guitype_haiku.App_file.is_background` | partial |
| `BQuery`, live | `Guitype_haiku.Query.live`, `Guitype_haiku.Query.holds` | partial |
| `watch_node` | | not yet |
| `BVolumeRoster` | | not yet |
| `BResources` | | not yet |
| `BEntry`, `BPath`, `BDirectory`, `BFile` | | not planned |
| `find_directory` | `Files.folder`, `Files.error_to_string` | partial |
| `find_path` | `Files.installation` | partial |
| `fs_stat_dev` | `Files.free_space` | done |
| Trash | `Files.trash` | done |
| Show in Tracker | `Files.reveal` | done |
| `BMessage` files | `Guitype_haiku.Message.read`, `Guitype_haiku.Message.write`, `Guitype_haiku.Message.find` | partial |

## Translation Kit

| Haiku | guitype | State |
|---|---|---|
| `BTranslationUtils`, `BTranslatorRoster` | `Canvas`, `Guitype_haiku.Thumbnail.set` | partial |

## Locale Kit

| Haiku | guitype | State |
|---|---|---|
| `BCatalog` | | not yet |
| `BDateFormat` | `Locale.date`, `Locale.month`, `Locale.first_weekday`, `Locale.weekday`, `Locale.weekday_initial`, `Locale.time` | partial |
| `BFormattingConventions` | `Locale.country` | partial |
| `BNumberFormat`, `BDurationFormat` | | not yet |

## Media Kit

| Haiku | guitype | State |
|---|---|---|
| `system_beep`, `add_system_beep_event`, `BMediaFiles` | `Sound.event`, `Sound.play` | done |
| `BSoundPlayer`, `BFileGameSound` | | not yet |
| `BMediaFile`, `BMediaTrack` | | not yet |

## Game and Device Kits

| Haiku | guitype | State |
|---|---|---|
| `BJoystick` | | not yet |
| `BWindowScreen`, `BDirectWindow` | | not planned |

## Network Kit

| Haiku | guitype | State |
|---|---|---|
| `BUrl`, HTTP requests | `Guitype_web.download`, `Guitype_web.create`, `Guitype_web.client`, `Guitype_web.request`, `Guitype_web.error_to_string` | partial |

## Package Kit

| Haiku | guitype | State |
|---|---|---|
| `BPackageRoster`, `BRepositoryCache`, `BPackageInfo` | `Guitype_haiku.Package_kit.repositories`, `Guitype_haiku.Package_kit.installed`, `Guitype_haiku.Package_kit.files`, `Guitype_haiku.Package_kit.local_folder`, `Guitype_haiku.Package_kit.error_to_string` | partial |
| `BPackageVersion` | `Guitype_haiku.Package_kit.compare_versions` | partial |
| `BRefreshRepositoryRequest`, `AddRepositoryRequest`, `DropRepositoryRequest` | `Guitype_haiku.Package_kit.refresh`, `Guitype_haiku.Package_kit.add_repository`, `Guitype_haiku.Package_kit.remove_repository` | done |
| `BPackageManager` | `Guitype_haiku.Package_kit.change` | partial |

## guitype's own

| What | guitype | State |
|---|---|---|
| Labelled fields | `Form`, `Form.Field` | done |
| Time of day | `Time_field` | done |
| Clickable card | `Tile`, `Tile.Name`, `Tile.Text` | partial |
| Round button of a sign, with progress | `Icon_button` | partial |
| Three dots that open a `BPopUpMenu` | `More_button` | done |
| Screenshots in a grid, each shown large | `Gallery` | done |
| Pictures shown large, one at a time | `Picture_viewer` | done |
| List or grid | `For` | done |
| Shown on a condition | `Show` | done |
| View of a value | `Match` | done |
| Back, forward and place | `Navigator`, `Navigator.Back`, `Navigator.Forward`, `Navigator.Up`, `Navigator.Place` | done |
| Program menu in a button | `Navigator.Menu` | done |
| Toolbar | `Tools` | done |
