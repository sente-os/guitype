# Coverage

What guitype offers of Haiku's API. **Partial**: the common cases. **Not planned**: OCaml, Eio or another library does it.

## Windows and views

| Haiku | guitype | State |
|---|---|---|
| `BWindow` | `Window` | partial |
| Shortcuts, `BMessageFilter` | `Window` (`shortcuts`) | done |
| `BWindow`, floating launcher | `Palette` | done |
| `BWindow`, under a Deskbar item | `Popover`, `App.on_tray` | done |
| `BView::MakeFocus` | `View.focus` | done |
| `BView`, custom drawing | `Canvas`, `Backdrop` | done |
| `BShape`, `BPicture`, `BGradient`, `BPolygon` | `Canvas` | partial |
| `BView`, pixel drawing | `Pixel_canvas` | partial |
| `BWindow`, skinned | `Skin_window` | partial |
| `BScreen` | | not yet |
| `BAlert` | `Dialog.alert`, `Dialog.tell` | done |
| `BToolTip` | `Canvas` (`tip`) | partial |
| `BCursor` | | not yet |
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
| `BTextControl`, for searching | `Search_field` | done |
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
| `BGroupLayout`, `BGroupView` | `Column`, `Row` | done |
| `BSpaceLayoutItem` | `Glue` | done |
| `BView::SetExplicitSize`, `BView::SetExplicitAlignment` | `Frame` | done |
| `BGridLayout`, `BGridView` | `Details`, `Details.Item`, `Details.Control` | partial |
| `BCardLayout`, `BCardView` | `Pages` | done |
| `BTabView`, `BTab` | `Tabs`, `Tabs.Tab` | done |
| `BScrollView`, `BScrollBar` | `Scroll` | done |
| `BSplitView` | | not yet |
| `BBox` | | not yet |
| `BSeparatorView` | `Separator` | done |
| `BLayoutBuilder` | | not planned |

## Application Kit

| Haiku | guitype | State |
|---|---|---|
| `BApplication` | `App.main`, `App.run`, `App.quit`, `App.error_to_string` | done |
| `B_SILENT_RELAUNCH` | `App.on_reopen` | done |
| `B_QUIT_REQUESTED`, settings | `App.on_settings`, `App.on_quit` | done |
| `BDeskbar` | `Haiku.Deskbar.add`, `Haiku.Deskbar.remove`, `Haiku.Deskbar.frame` | partial |
| Settings files | `Setting.flag`, `Setting.text`, `Setting.number`, `Setting.int`, `Setting.value`, `Setting.error_to_string` | partial |
| `BAboutWindow` | `App.run` (`about`) | done |
| `BLooper`, `BHandler`, `BMessage` | `App.fork` | done |
| `BRoster` | `Program.start`, `Program.activate`, `Program.open_url`, `Program.error_to_string` | partial |
| `BClipboard` | `Clipboard.copy` | partial |
| Dropped files, `RefsReceived`, `ArgvReceived` | `Window`, `App.on_open` | done |
| `BNotification` | `Notification.show`, `Notification.error_to_string` | partial |
| `BKeyStore`, `BKey`, `BPasswordKey` | `Haiku.Keystore.keyrings`, `Haiku.Keystore.keys`, `Haiku.Keystore.add`, `Haiku.Keystore.remove`, `Haiku.Keystore.applications`, `Haiku.Keystore.remove_application`, `Haiku.Keystore.error_to_string` | partial |
| `BMessageRunner` | | not planned |

## Storage Kit

| Haiku | guitype | State |
|---|---|---|
| `BFilePanel` | `Dialog.open_files`, `Dialog.choose_folder`, `Dialog.save_file` | done |
| `BNode` attributes | `Haiku.Attribute.read`, `Haiku.Attribute.write`, `Haiku.Attribute.remove`, `Haiku.Attribute.copy`, `Haiku.error_to_string` | partial |
| `BMimeType`, `BNodeInfo` | `Haiku.File_type.install`, `Haiku.File_type.claim`, `Haiku.File_type.of_file`, `Haiku.File_type.set` | partial |
| Thumbnails | `Haiku.Thumbnail.set`, `Haiku.Thumbnail.valid` | done |
| `fs_create_index` | `Haiku.File_type.install` | done |
| `BAppFileInfo` | `Haiku.App_file.set_signature`, `Haiku.App_file.is_background` | partial |
| `BQuery`, live | `Haiku.Query.live`, `Haiku.Query.holds` | partial |
| `watch_node` | | not yet |
| `BVolumeRoster` | | not yet |
| `BResources` | | not yet |
| `BEntry`, `BPath`, `BDirectory`, `BFile` | | not planned |
| `find_directory` | `Files.folder`, `Files.error_to_string` | partial |
| Trash | `Files.trash` | done |
| Show in Tracker | `Files.reveal` | done |
| `BMessage` files | `Haiku.Message.read`, `Haiku.Message.write`, `Haiku.Message.find` | partial |

## Translation Kit

| Haiku | guitype | State |
|---|---|---|
| `BTranslationUtils`, `BTranslatorRoster` | `Canvas`, `Haiku.Thumbnail.set` | partial |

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
| `BUrl`, HTTP requests | `Download.file`, `Download.error_to_string` | partial |

## Package Kit

| Haiku | guitype | State |
|---|---|---|
| `BPackageRoster`, `BRepositoryCache`, `BPackageManager` | | not planned |

## guitype's own

| What | guitype | State |
|---|---|---|
| Labelled fields | `Form`, `Form.Field` | done |
| Time of day | `Time_field` | done |
| Clickable card | `Tile`, `Tile.Name`, `Tile.Text` | partial |
| List or grid | `For` | done |
| Shown on a condition | `Show` | done |
| View of a value | `Match` | done |
| Back, forward and place | `Navigator`, `Navigator.Back`, `Navigator.Forward`, `Navigator.Up`, `Navigator.Place` | done |
| Toolbar | `Tools` | done |
