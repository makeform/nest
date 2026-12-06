# Change Logs

## v2.2.2

 - `export`: relative `path` for multi-level headers ( @plotdb/form >= 0.4.0 ), with an entry level ( `第 N 筆`, i18n ) in list mode
 - `export`: an empty `placeholder` column in list mode when there is no entry, so the group stays in sheets
 - upgrade `@plotdb/srcbuild` and `fedep` ( npm audit: no high / critical left )


## v2.2.1

 - fix bug: conditions in object mode throw since `ctx` reads `obj.data.list`. `idx` is -1 in object mode
 - fix bug: infinite recursion when a parent `meta` handler deserializes child widgets, since child `meta` is relayed to parent. relay is skipped while relaying


## v2.2.0

 - `resolve` in list mode supports selectors in the first segment: `*`, `#<key>`, `:nth-child(<n>)` and index numbers.
   paths without a selector still fan out across all entries.
 - warn if a nest in a composer document has conditions, which may conflict with ones managed by the root.


## v2.1.1

 - fix bug: `apply` throws ReferenceError with targets deeper than 2 levels, since it uses undefined `config`


## v2.1.0

 - support ctx in condctrl to provide information such as idx and context object to cond func
 - support `settle` api for waiting until entries are created, inited and conditions are applied
 - `settle` also waits for internal updates, which may otherwise override values set after them
 - export: prepend nest title to headers in list mode, so entries of different lists are distinguishable


## v2.0.2

 - fix bug: fields that are not used are still used to update blocks that are not created in remeta


## v2.0.1

 - upgrade dependencies


## v2.0.0

 - breaking changes: instead of `change` event, rely on `value()` api to update internal value so caller can track when value update is complete.
 - remove sig.same related function due to value / change api update
 - support `export` api


## v1.0.11

 - fix bug: fields not available in docroot mode.


## v1.0.10

 - support `paths` and `resolve` api
 - upgrade dependencies


## v1.0.9

 - fix bug: `autofill` doesn't work (caused by incorrect field access)


## v1.0.8

 - fix bug: v0.3.16 changes isn't correctly applied in v1.0.7


## v1.0.7

 - apply v0.3.16 feature changes


## v1.0.6

 - apply v0.3.14 feature changes


## v1.0.5

 - apply v0.3.13 bug fix


## v1.0.4

 - fix bug: exception when validating. ensure widget existence before calling its API


## v1.0.3

 - disable manager if widget is disabled.


## v1.0.2

 - fix bug: value in list isn't set, possibly due to race condition between value update and init entry.
   solved by always setting value after entry is inited


## v1.0.1

 - fix bug: only validate fields that are not disabled.
 - cascade meta update from child up via meta event.
 - support depth option in manager api call based on upcoming @plotdb/form API changes
 - add a sample implementation with condctrl assuming formmgr.condctrl is


## v1.0.0

 - support doctree and composing options


## v0.3.16

 - reverse changes in 3.14 and 3.15
 - fix bug: `onchange` isn't fired due to internal update check.


## v0.3.15

 - fix bug: missing end comment mark


## v0.3.14

 - remove on change handler


## v0.3.13

 - fix bug: sig.same returned inversed result


## v0.3.12

 - support meta event with additional option parameter


## v0.3.11

 - fix bug: deserialize when block initialization should be called with `init: true` to prevent premature validation


## v0.3.10

 - fix bug: typo when building key hash


## v0.3.9

 - fix bug: when updating values, entry objects will be deleted if new value contains some entries with the same key 


## v0.3.8

 - prevent accessing of uninitialized cond and visibility object in block and visibility handler


## v0.3.7

 - transform for i18n in widget when rendering only if language is changed to optimize responsiveness.
 - render widget along with i18n transformation to optimize rendering performance
 - replace `sig` dynamics with a single flag.
 - replace `init.nest` with `@makeform/nest:init` event


## v0.3.6

 - prevent empty yet not required fields from blocking widget status update


## v0.3.5

 - fix bug: meta fallback to `{}` in `remeta`, if not provided
 - upgrade dependency


## v0.3.4

 - fix bug: parent readonly attribute didn't correctly reflect in child widets
 - fix bug: user can still add / remove should not be able to readonly
 - ensure pareny readonly attribute works even with child conditions
 - tweak condctrl code naming and api interface
 - add `baseRule` option in condctrl for overwriting conditions
 - add document about condctrl


## v0.3.3

 - fix bug: exception when condctrl is used along with widgets without meta.


## v0.3.2

 - optimize recursive rendering by bookkeeping a dirty list


## v0.3.1

 - add `fill` mixin in `mixin.pug` for auto filling content


## v0.3.0

 - `is-required` now won't be affected by `enabled` flag
 - propagate readonly into sub-fields
 - hide `add` and `delete` buttons in view mode from code


## v0.2.9

 - fix bug: validate doesn't correctly reflect status 3 from child widgets


## v0.2.8

 - fix bug: ensure obj.data.object availability


## v0.2.7

 - refactor `init.nest` function
 - support `adapt` api


## v0.2.6

 - add `autofill` ld selector
 - call child init with internal `obj` in widget context.


## v0.2.5

 - add `lng` Pug mixin support
 - add `isVisible` and `isEnabled` in cond api
 - add `subcond` api for recursively run condition controller
 - add `active` api to directly


## v0.2.4

 - fix bug: `fromSource` causes parent nest unsync with its widgets. replace `fromSource` with `sig` mechanism.


## v0.2.3

 - update widget value with `fromSource` flag to prevent massive update with any editing.


## v0.2.2

 - fix bug: ensure interface existence before calling adapt


## v0.2.1

 - fix bug: adapt api doesn't recursively call widget's adapt api


## v0.2.0

 - support `lng` ld selector for togglging block based on lng. requires `@plotdb/block` > v5.5.3


## v0.1.2

 - fix bug: i18n doesn't work. fields transforming and rendering are still required


## v0.1.1

 - fix bug: check `obj.entry[ctx.key]` in debounce function to prevent exception caused by race condition


## v0.1.0

 - proper document init order
 - add `display` option to support toggling active item
 - fallback viewcfg to {} to prevent exception and simplify api
 - add `condctrl` and condition support
 - support additional init function
 - support `manager.changed` event for deep nested widgets
 - check field availability before accessing and always fire exception
 - directly support visibility control
 - provide acommpanying mixin including `widget` and `vis` mixins in pug.
 - recursive validation check only fields that are not disabled
 - pass `force` option into recursive validation


## v0.0.6

 - support `instance` option for i18n


## v0.0.5

 - support custom validation function


## v0.0.4

 - support `onchange` parameter for extending nest with custom actions when there are changes.


## v0.0.3

 - fix bug: `empty` should be checked based on mode


## v0.0.2

 - use `nested` instead of `error` to indicate a nested error.


## v0.0.1

 - init release

