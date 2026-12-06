module.exports =
  pkg:
    extend: {name: "@makeform/common"}
    i18n:
      en: entry: '#{n}'
      "zh-TW": entry: "第 {n} 筆"
    dependencies: [
      {name: "proxise"}
      {name: "ldview"}
      {name: "@plotdb/form"}
    ]
  init: (opt) ->
    # subinit > init > @widget is created.
    # thus, when subblock fire `init.nest`, widget can be consider prepared
    # we may consider adding `widget.inited` event in @makeform/base
    opt.pubsub.fire \subinit, mod: mod(opt)

mod = ({root, ctx, data, parent, t, i18n, manager, pubsub}) ->
  {ldview, form} = ctx
  obj =
    host: {}
    data:
      list: []  # for list mode
      object: {} # for object mode
    fields: null
    entry: {} # for non-serializable objects associated with entries in data.list by key
    ready: {} # promises of entry initialization by key, for `settle`
    subcond: ({field, key}) -> if !key => [v.subcond for k,v of @entry].filter(->it)

  _adapt = (itf) ->
    if !(itf and itf.adapt) => return
    itf.adapt({} <<< obj.host <<< {
      upload: ({file, progress, alias}) ~>
        obj.host.upload({file, progress, alias: alias or name})
    })

  f = (opt = {}) ~>
    obj <<< opt{fields or {}, conditions, onchange, validate, instance, autofill, adapt, doctree, composing}
    obj.mode = opt.mode or \list
    obj.display = opt.display or \all # active or all
    obj.viewcfg = opt.view or {}
    # obj.init should be available since obj.init will be prepared synchronously in init below.
    Promise.resolve!
      .then -> obj.init!
      .then (ctx) -> if opt.init => opt.init.apply obj._ctx, [obj]

  pubsub.on \@makeform/nest:init, f
  # potential ambigious event name thus we deprecated it. use `@makeform/nest:init` instead
  pubsub.on \init.nest, f

  init: ->
    # from htc-viveland-2025. however, we need to cache the original readonly value,
    # and take into account the effects of the conditions
    lc =
      meta: {}
      # readonlys[entry key][field name]:
      #   original readonly value for widget <field name> in <entry key>
      readonlys: {}
      # use to store last value of readonly
      # since we still control some edit functions
      # we can use this to decide whether to accept update or not
      # it can be true, false or undefined
      readonly: undefined

    remeta = (meta = {}, o = {}) ->
      lc.meta = JSON.parse(JSON.stringify(meta))
      if lc.readonly == lc.meta.readonly => return
      lc.readonly = !!lc.meta.readonly
      for k,v of obj.entry =>
        for n, f of v.fields =>
          if !(itf = v.block?[n]?cfg?itf) => continue
          if !(lc.readonlys[k] or {})[n]? => lc.readonlys{}[k][n] = !!f.meta.readonly
          # field should always be readonly if widget is readonly.
          nv = if lc.readonly => lc.readonly else lc.readonlys[k][n]
          m = itf.serialize!
          # don't deserialize if no change to optimize performance.
          if m.readonly == nv => continue
          m.readonly = nv
          itf.deserialize m, o

    @on \meta, (m, o) ~> remeta @serialize!, o
    remeta data
    @on \mode, (m) ~> for k,v of obj.entry => v.formmgr.mode m

    # we need change event to notify parent that values are changed.
    # parent nest widget relys on widget's change event to update value, so it's necessary.
    # we also have to listen to it to update our internal value state.
    # we can consider reimplement value storing approach,
    # so retriving value from a nest widget triggers cascading process
    # 資料更新兩條路:
    #  - value(data): 外部設定值進來 nest
    #  - change: 內部欄位更新通知 nest
    # 元件取值會拿 `_value`. 但 nest 本身維護資料在 obj.data.
    # 因此:
    #  - 外部更新 (value): 觸發 vuh > obj.data 更新, 寫入 fmgr 以更新元件.
    #    _value 比我們還新, 保持同步.
    #  - 內部更新 (change): 任何更新都呼叫內部 update -> 呼叫 value 更新元件 _value
    #    該更新會再次觸發 vuh  到此.
    # 要注意內外 ( obj.data & _value ) 必須是不同物件, 這樣才不會被 is-equal 擋掉,
    # 造成 change event 缺失. 只要有編輯, change event 就必須發出給上層,
    # 而這在此是經由 update 裡的 value 觸發.
    # 就寫法: 內部監聽 change, 來寫值 (實際不必要)
    # @on \change, @_value-update-handler = (d = {}) ->
    @_value-update-handler = (d = {}) ->
      obj.data = d
      if obj.mode == \list =>
        obj.data.[]list
        keyhash = Object.fromEntries obj.data.list.map(->[it.key,true])
        if !obj.active-key => obj.active-key = (obj.data.list.0 or {}).key
        for k,v of obj.entry => if !keyhash[k] => delete obj.entry[k]
        for k,v of obj.ready => if !keyhash[k] => delete obj.ready[k]
        obj.view.render!
        p = Promise.all(obj.data.list.map (e) ->
          if !obj.entry[e.key] => return
          ps = [v for k,v of obj.entry[e.key].block or {}].map -> it.init!
          Promise.all ps
            .then -> obj.entry[e.key].formmgr.value e.value
            .then -> if obj.onchange => obj.onchange {formmgr: obj.entry[e.key].formmgr}
        )
      else
        # if data of this field were from some other fields, it may not contain data.object.
        # thus we must make sure it exist.
        obj.data.{}object
        key = undefined
        ps = [v for k,v of (obj.entry[key].block or {})].map -> it.init!
        p = Promise.all ps
          .then -> obj.entry[key].formmgr.value obj.data.object
          .then -> if obj.onchange => obj.onchange {formmgr: obj.entry[key].formmgr}
      return obj.applying = p

    _viewcfg = (viewcfg) ~>
      update = ~>
        # obj.data{sig} is deprecated. here we still keep it's value. see sig object comments above.
        v = if obj.mode == \list => obj.data{list,sig} else obj.data{object,sig}
        if !v.sig => delete v.sig
        # this helps update widget value and trigger change event.
        # change event is mandatory because parent widgets will need it to update
        obj.updating = @value v
      action-click =
        add: ->
          if lc.readonly => return
          list = obj.data.list
          list.push {value: {}, key: Math.random!toString(36).substring(2), idx: list.length + 1}
          update!
          obj.view.render!
          # ld-each entry may need i18n translation again if we change language after ldview inited.
          # thus, we will transform everytime after rendering.
          # we may need a better way to handle this.
          if obj.instance and obj.instance.transform => obj.instance.transform \i18n
        delete: ({node, ctx, ctxs}) ->
          if lc.readonly => return
          list = obj.data.list
          list.splice list.indexOf(ctx), 1
          list.map (d,i) -> d.idx = i + 1
          delete obj.entry[ctx.key]
          delete obj.ready[ctx.key]
          update!
          obj.view.render!

      block-processor =
        init: ({node, entry, name, bobj, cfg}) ~>
          if !cfg =>
            try
              if !obj.fields[name] or !(cfg = JSON.parse JSON.stringify obj.fields[name]) =>
                throw new Error("config not found for field #{name}")
            catch e
              console.warn "exception when parsing block data for field name `#name`."
              throw e
          if !cfg.meta.title => cfg.meta.title = name
          entry.block[name] =
            cfg: cfg
            path: name
            inited: false
            init: proxise -> if @inited => return Promise.resolve!
          node.classList.toggle \d-none, true
          # ensure the init rendering align with config
          if lc.readonly => cfg.meta.readonly = true
          Promise.resolve!
            .then ~>
              if bobj => return cfg <<< {root: node} <<< bobj{itf, bi}
              bdef = if typeof(cfg.type) == \object => cfg.type
              else if typeof(cfg.type) == \string => {name: cfg.type, version: \main}
              else {name: '@makeform/input', version: \main}
              manager.from bdef, {root: node, data: cfg.meta}
                .then (o) ~>
                  cfg <<< {itf: o.interface, bi: o.instance, root: node}
            .then ~>
              # again since remeta may be called before module loaded
              itf = cfg.itf
              # update entry.fields for condctrl regardless of bobj or not
              entry.fields[name] <<< cfg{itf, bi, root}
              if lc.readonly => cfg.meta.readonly = true
              itf.deserialize cfg.meta, {init: true}
              _adapt itf
              entry.formmgr.add {widget: itf, path: name}
              itf.mode entry.formmgr.mode!
              entry.block[name].inited = true
              entry.block[name].init.resolve true
              if itf.manager!length => @fire \manager.changed
              itf.on \manager.changed, ~> @fire \manager.changed
              # 轉發中不再轉發: 父層 meta handler 若回頭 deserialize 子欄位, 會無限遞迴
              itf.on \meta, ~>
                if lc.relaying => return
                lc.relaying = true
                try @fire \meta, @serialize! finally lc.relaying = false
              if !(itf.ctrl and (ret = itf.ctrl!) and ret.condctrl) => return
              entry.subcond = ret.condctrl
            .catch (e) -> return Promise.reject(e)
        handler: ({node, name, ctx}) ->
          cfg = (((obj.entry[ctx.key] or {}).block or {})[name] or {}).cfg or {}
          vis = (((obj.entry[ctx.key] or {}).cond or {})._visibility or {})[name]
          node.classList.toggle \d-none, (vis? and !vis)
          # we should render subblock when this block is rendered.
          # however, when there are many widgets,
          # this might lead to significant performance issue.
          # the main reason is because for now every value change leads to a rerendering
          # of the whole form.
          # we will have to refactor the whole form design about rendering to improve this.
          if !cfg.itf => return
          # TODO this seems to not work since once we render more than once,
          # widget still be rendered. consider remove this.
          if (dirty = obj.entry[ctx.key].dirty) and dirty.size =>
            if dirty.has name => dirty.delete name
            return
          if cfg.lng != i18n.language =>
            cfg.bi.transform \i18n
            cfg.lng = i18n.language
            # we suppose widget should render themselves for meta/value update,
            # thus re-render is not necessary everytime;
            # so we move it inside language transform block.
            cfg.itf.render!

      handler =
        add: ({node, ctx}) ~> node.style.display = if (@mode! == \view or lc.readonly) => \none else ''
        "no-entry": ({node}) ~> node.classList.toggle \d-none, @content!length
        entry:
          init:
            "@": ({ctx, node, views}) ~>
              init = (ret = {}) ~>
                ps = []
                obj.docroot = ret.host
                # cond use itf from fields. yet obj.fields is shared. so we dup it here.
                # ctx.key for object mode will be undefined.
                obj.entry[ctx.key] =
                  fields: {}
                  doctree: blocks
                  block: {}
                  formmgr: fmgr = new form.manager!
                  cond: new condctrl base-rule: ({meta}) -> if lc.readonly => meta.readonly = true
                # FMGR/COND this is a experimental implementation of condition directly in formmgr,
                # which attempt to support condition directly in formmgr.
                # before we finalize the implementation, keep the sample code here for reference.
                # see also FMGR/COND below
                # fmgr.condition!reset conditions: /* TBD, such as obj.cx */
                if obj.docroot =>
                  blocks = obj.docroot.nodemgr!blocks!
                  entry = obj.entry[ctx.key]
                  for b in blocks =>
                    name = b.node.id
                    dom = obj.docroot.nodemgr!get-dom {id: name}
                    meta = b.block.interface.serialize!
                    entry.fields[name] = {meta}
                    ps.push block-processor.init {
                      entry, name, cfg: {meta}
                      node: dom
                      bobj: {itf: b.block.interface, bi: b.block.instance}
                    }
                else for k,v of obj.fields => obj.entry[ctx.key].fields[k] = {} <<< v
                <~ Promise.all ps .then _
                # in a composer document, conditions are expected to be managed by the root ( @plotdb/form conditor ).
                # conditions here still work, but may conflict with those.
                if obj.docroot and !obj.warned and (
                  (obj.conditions or []).length or [v for k,v of obj.entry[ctx.key].fields].some(-> it.meta?condition)
                ) =>
                  obj.warned = true
                  console.warn "[@makeform/nest] conditions in nest under a composer document may conflict with ones managed by the root."
                obj.entry[ctx.key].cond.init {
                  fields: obj.entry[ctx.key].fields
                  conditions: obj.conditions or []
                  ctx: ~>
                    # object 模式沒有 list ( 也沒有 key ), idx 給 -1
                    idx = (obj.data.list or []).findIndex -> it.key == ctx.key
                    {idx, key: ctx.key}
                }
                <~ fmgr.value ctx.value, {init: true} .then _
                fmgr.mode @mode!
                debounce 350 .then ->
                  # prevent exception caused by quick deletion
                  if !obj.entry[ctx.key] => return
                  obj.entry[ctx.key].cond.run!
                  # fmgr.condition!run! # see FMGR/COND above
                  views.0.render!
                fmgr.on \change, (info) ->
                  if !obj.entry[ctx.key] => return
                  obj.entry[ctx.key].cond.run!
                  # fmgr.condition!run! # see FMGR/COND above
                  # dirty: record changed paths to ensure minimal rendering.
                  # when render with dirty items: only render those in dirty set.
                  # otherwise render everything.
                  if !obj.entry[ctx.key].dirty => obj.entry[ctx.key].dirty = new Set!
                  if info and info.path => obj.entry[ctx.key].dirty.add info.path
                  views.0.render!
                  if obj.mode == \list =>
                    # ctx may not be the original object, because it may be updated
                    # and this is init which will only be called once.
                    # thus we get the data object directly from obj.data.list
                    if !(ret = obj.data.list.filter(-> it.key == ctx.key).0) => return
                    ret.value = JSON.parse(JSON.stringify(fmgr.value!))
                  else
                    obj.data.object = JSON.parse(JSON.stringify(fmgr.value!)) or {}
                  update!
                @fire \manager.changed
                if obj.instance and obj.instance.transform => obj.instance.transform \i18n

              # composing: focus on nodetree editing and don't render entry
              p = if !(obj.doctree and !obj.composing) => init!
              else obj.doctree {root: node.querySelector('[ld=docroot]') or node} .then init
              # `settle` shouldn't hang on failed entries
              obj.ready[ctx.key] = Promise.resolve(p).catch (e) -> console.error e

            block: ({node, ctxs, ctx}) ~>
              entry = obj.entry[ctx.key]
              name = node.dataset.name
              block-processor.init {node, entry, name}

          handler:
            delete: ({node, ctx}) ~> node.style.display = if (@mode! == \view or lc.readonly) => \none else ''
            "@": ({node, ctx}) ~>
              if obj.display == \active =>
                node.classList.toggle \d-none, (ctx.key != obj.active-key)
              if !obj.doctree or obj.composing => return
              if !((docroot = obj.docroot) and docroot.nodemgr) => return
              blocks = if docroot => docroot.nodemgr!blocks! else null
              entry = obj.entry[ctx.key]
              for b in blocks =>
                name = b.node.id
                dom = docroot.nodemgr!get-dom {id: name}
                block-processor.handler {node: dom, name, ctx}

            lng: ({node}) ~>
              node.classList.toggle \d-none, !(
                i18n.language.startsWith(node.dataset.lng) or
                i18n.language.startsWith("#{node.dataset.lng}-")
              )
            visibility: ({node, ctx}) ~>
              name = node.getAttribute \data-name
              node.classList.toggle \d-none, false
              vis = (((obj.entry[ctx.key] or {}).cond or {})._visibility or {})[name]
              node.classList.toggle \d-none, (vis? and !vis)
            autofill: ({node, views, ctx}) ~>
              name = node.dataset.name
              cfg = (((obj.entry[ctx.key] or {}).block or {})[name] or {}).cfg or {}
              if cfg and cfg.itf =>
                if !cfg.autofill => cfg.itf.on \change, (cfg.autofill = -> views.0.render \autofill)
                node.textContent = cfg.itf.content!
              else if obj.autofill? => node.textContent = obj.autofill {name}

            block: ({node, ctxs, ctx}) ~>
              name = node.getAttribute(\data-name)
              block-processor.handler {node, name, ctx}

      opt = {} <<< (viewcfg.common or {}) <<< {
        init-render: false
        root: root
        # this may lead to name collision of `key` and fields named `key` in object mode.
        # since only `ctx.key` is used above we may consider using `{}` instead.
        ctx: -> obj.data.object or {}
      }

      # for list mode
      if obj.mode == \list =>
        opt.{}action.{}click.add = action-click.add
        opt.{}handler["no-entry"] = handler["no-entry"]
        opt.{}handler.add = handler.add
        opt.{}handler.entry =
          list: -> obj.data.list or []
          key: -> it.key
          view: {} <<< (viewcfg.entry or {})
        opt.handler.entry.view
          ..{}action.{}click.delete = action-click.delete
          ..{}init <<< handler.entry.init
          ..{}handler <<< handler.entry.handler
      else
        # for object mode
        opt.{}init <<< handler.entry.init
        opt.{}handler <<< handler.entry.handler
      return opt

    obj.init = proxise.once ~>
      if obj.inited => return
      obj._ctx = @
      obj.inited = true
      if !obj.fields => return
      obj.view = new ldview _viewcfg obj.viewcfg
      <~ obj.view.init!then _
      i18n.on \languageChanged, -> obj.view.render \lng
      obj.view.render!
      return @

    obj.init!

  render: -> if obj.view => obj.view.render!
  is-equal: (a,b) -> JSON.stringify(a) == JSON.stringify(b)
  is-empty: (a) ->
    if obj.mode == \list => return !a or JSON.stringify(a) == "{}" or !a.list or !a.list.length
    return !a or JSON.stringify(a) == "{}"
  content: ->
    if obj.mode == \list => obj.data.list # for term validation to work.
    else obj.data.object
  value: (v) ->
    if arguments.length => return @_value-update-handler v
    return if @_value? => JSON.parse(JSON.stringify(@_value)) else @_value
  validate: (opt = {}) ->
    ps = [v for k,v of obj.entry or {}]
      .map (o) ->
        Promise.all([v for k,v of o.block].map -> v.init!)
          .then (r) ->
            is-init = r.filter(->it).length or opt.init
            ws = [v for k,v of o.block]
              .filter -> it.cfg.itf and !it.cfg.itf.disabled!
            check-ws = ws
              .filter ->
                it.cfg.itf and
                (
                  !it.cfg.itf.is-empty! or
                  # consider not-required empty fields as mandatory to check
                  # thus it won't prevent base widget from being considered finished
                  (it.cfg.itf.is-empty! and !it.cfg.itf.is-required!) or
                  it.cfg.itf.status! == 2
                ) and
                !it.cfg.itf.disabled!
              .map -> {widget: it.cfg.itf, path: it.path}
            if !check-ws.length and !opt.force =>
              o.status = 1
              return o
            check-ws = if opt.force => null else check-ws
            o.formmgr.check check-ws, {now: true, init: is-init, force: opt.force}
              .then (r) ->
                o.status = if r.length => 2
                else if is-init or (check-ws and check-ws.length < ws.length) => 1
                else if (check-ws or []).filter(->it.widget.status! == 3).length => 3
                else 0
                return o
    Promise.all ps
      .then (rs) ~>
        count = [0,0,0,0]
        rs.forEach (o) -> count[o.status]++
        if count.2 => return ["nested"]
        Promise.resolve!
          .then ->
            if !obj.validate => return
            obj.validate opt, obj
          .then (ret) ->
            if ret => return that
            # some fields are not touched or editing, thus this widget is editing
            if count.1 or count.3 => return {status: 3, errors: []}
            return []

  adapt: (host) ->
    obj.host = host
    if obj.adapt => obj.adapt host
    for key,entry of obj.entry => for name, field of entry.fields => if field.itf => _adapt field.itf

  manager: ({depth = 0} = {}) ->
    ret = [v for k,v of obj.entry or {}].map(->it.formmgr).filter(->it)
    # disable `self-owned managers` based on disable status of the nest itself
    ret.map ~> it.disable !!@disabled!
    if depth == 1 => return ret
    for k,v of obj.entry => for g,u of v.block =>
      if u.cfg.itf and (mgrs = u.cfg.itf.manager({depth: depth - 1})).length => ret ++= mgrs
    # only disable `submanager` if nest itself is disabled.
    if @disabled! => ret.map ~> it.disable true
    return ret
  ctrl: ->
    toggle: (o = {}) ~>
      if o.key => obj.active-key = o.key
      obj.view.render!
    condctrl: -> return Object.fromEntries [[k,v.cond] for k,v of obj.entry]

  # paths(path): return available next-segment options after the given path prefix.
  # delegates to the entry's formmgr; all entries share the same field structure.
  paths: (path) ->
    entry = if obj.mode == \object
      then obj.entry[undefined]
      else (Object.values obj.entry).0
    if !entry => return []
    entry.formmgr.paths path

  # resolve(path): traverse path and return matching widget(s).
  # object mode: single entry delegation.
  # list mode: entries chosen by a selector in the first segment ( see @plotdb/form conditor ):
  #   `*`, `#<key>`, `:nth-child(<n>)` ( from 1 ) or a number ( index from 0 ).
  #   without a selector, fan out across all entries, same as `*`.
  resolve: (path) ->
    if !path or !path.length => return []
    if obj.mode == \object =>
      entry = obj.entry[undefined]
      if !entry => return []
      return entry.formmgr.resolve(if path.0 == \* => path.slice(1) else path)
    [h, ...t] = path
    keys = obj.data.list.map -> it.key
    sel = if h == \* => keys
    else if typeof(h) == \number => [keys[h]]
    else if typeof(h) == \string and (m = /^#(.+)$/.exec h) => [m.1]
    else if typeof(h) == \string and (m = /^:nth-child\((\d+)\)$/.exec h) => [keys[+m.1 - 1]]
    else null
    if sel => path = t else sel = keys
    ret = []
    for k in sel => if obj.entry[k] => ret ++= obj.entry[k].formmgr.resolve path
    ret

  # settle(): wait until entries are created, their widgets are inited and conditions are applied.
  # entries in docroot mode are created asynchronously, so `value()` may resolve before they are ready.
  # updates may be triggered while waiting, so wait again until they stop.
  settle: ->
    _ = (count = 0) ->
      [a, u] = [obj.applying, obj.updating]
      Promise.all [a, u].map -> Promise.resolve(it).catch ->
        .then ->
          keys = if obj.mode == \list => (obj.data.list or []).map(-> it.key) else [undefined]
          Promise.all keys.map (k) ->
            Promise.resolve(obj.ready[k])
              .then -> if (e = obj.entry[k]) => Promise.all [v.init! for n,v of e.block]
              .then ->
                if !(e = obj.entry[k]) => return
                e.cond.run!
                if e.formmgr.settle => e.formmgr.settle!
        .then -> if count < 10 and (a != obj.applying or u != obj.updating) => _ count + 1
    _!

  # export(): return flat column array for spreadsheet export.
  # object mode: single manager. list mode: one manager per entry, ordered by obj.data.list,
  # with entry index prepended to sort-key / uid and an entry level ( e.g., `第 2 筆` ) to path.
  # `path` is relative ( @plotdb/form >= 0.4 prepends nest title ); `header` keeps the full text for older forms.
  export: ->
    title = @_meta.title or ""
    cols = []
    if obj.mode == \object =>
      entry = obj.entry[undefined]
      if !entry => return []
      cols = entry.formmgr.export!map (col) ->
        col.path = col.path or [col.header or '']
        col.header = if col.header => "#title / #{col.header}" else title
        col
    else
      (obj.data.list or []).map (e, i) ->
        entry = obj.entry[e.key]
        if !entry => return
        label = t(\entry)
        label = if ~label.indexOf('{n}') => label.replace('{n}', i + 1) else "(#{i + 1})"
        cols ++= entry.formmgr.export!map (col) ->
          col.sort-key = [i] ++ col.sort-key
          col.uid      = "#{i + 1}|#{col.uid}"
          col.path     = [label] ++ (col.path or [col.header or ''])
          col.header   = "#title(#{i + 1}) / #{col.header}"
          col
      # keep an empty column when there is no entry, so the group won't vanish from sheets.
      # dropped by the merging side once any record has entries ( its path is a prefix of theirs ).
      if !cols.length => cols = [{uid: "", path: [], header: title, sort-key: [], value: '', placeholder: true}]
    cols
