-- Explicit display-only external source. Never participates in local pricing/advice.
local R,W=TwichUI,TwichUI.Workshop
local B,J=W.Bridge,W.BridgeCodec
local M={KEY='server',METRICS={{'recent','Recent listing price'},{'minimum','Minimum listing price'},{'supply','Observed supply'}}}
W.ServerMarket=M
M.AVAILABILITY={priced='Priced observations available',supply_only='Supply observed; supported price unavailable',
    observed_absent='Observed absent; price unavailable',unknown_coverage='Observation coverage unknown',
    outside_scope='Market history not included in this update.',unsupported='External evidence unsupported',
    invalid_generation='External generation rejected',unavailable='External history unavailable',variant_required='Choose an exact server variant',
    not_observed='No delivered record; absence is not established',summary_only='Detailed history is not delivered in a compact summary',loading='Validating this market partition',combat='Open again after combat'}
function M.AvailabilityText(state) return M.AVAILABILITY[state] or 'External history unavailable' end
function M.Context()
    local m=B.Market();local status=B.Status()
    local label=m and ('Market server · '..m.region:upper()..' · '..(m.player_ruleset~=J.NULL and m.player_ruleset or 'ruleset unverified')..' · house '..m.house_id) or 'Market server · '..status.state
    return {external=true,key='server:'..(status.generation or status.state),label=label,generation=status.generation,identity=m}
end
function M.Catalog(opt)
    if not B.Status().ready then return {rows={},index={},seen={},unavailable=B.Status().loading and 'loading_bridge' or 'bridge_unavailable',Step=function()return true end} end
    opt=opt or {}
    local focus=W.Int(opt.item or tonumber(opt.query),1,W.MAX_ID)
    return W.AuctionBrowseData.Job({sources={},market=nil,index=true,catalog=opt.catalog,item=focus,query=opt.query,category=opt.category,quality=opt.quality,
        enumerate=function(add,tick,job)
            if focus and B.Status().summary then return end
            if opt.scope=='tracked' then
                for id,on in pairs(W.AdvisorData.Tracked()) do if on then add(id);tick();if job.capped then break end end end
            elseif opt.scope=='bags' then
                local api=C_Container
                if not(api and api.GetContainerNumSlots and api.GetContainerItemInfo) then job.unavailable='Bag information unavailable';return end
                for bag=0,(NUM_BAG_SLOTS or 4) do for slot=1,math.min(api.GetContainerNumSlots(bag) or 0,200) do
                    local entry=api.GetContainerItemInfo(bag,slot);local id=type(entry)=='table' and W.Int(W.Plain(entry.itemID),1,W.MAX_ID)
                    if id then add(id) end
                    tick();if job.capped then return end
                end end
            else local ok,why=B.EachItem(add,tick,function()return job.capped end);if not ok then job.unavailable=why end end
        end})
end
function M.Variants(item)
    local out={{'','Choose exact server variant'}};local variants,cut=B.Variants(item or 0,100)
    for i,key in ipairs(variants or {}) do out[#out+1]={key,B.Status().summary and ('Observed variant '..i) or ('Variant '..key:sub(1,16))} end
    if cut then out[#out+1]={'','More variants omitted from this selector'} end
    return out
end
-- Resolve only identities whose complete upstream meaning is established.
-- A single delivered record is not proof of a match (selected scopes may omit others).
function M.ResolveVariant(item,identity)
    identity=identity or {}
    local keys,why=B.Variants(item,100)
    if not keys then return nil,why end
    local explicit=identity.serverVariant
    if explicit then
        local r=B.Record(item,explicit)
        return r and explicit or nil,r and "explicit_exact" or "not_observed"
    end
    local native=identity.itemKey or identity
    if (native.itemSuffix or 0)~=0 or (native.itemLevel or 0)~=0 or (native.battlePetSpeciesID or 0)~=0 or identity.variant then
        return nil,"native_variant_mapping_unavailable"
    end
    local match
    for _,key in ipairs(keys) do
        local r=B.Record(item,key)
        if r and r.identity_basis=="exact_upstream" and type(r.variant_json)=="string" then
            local ok,d=pcall(J.Parse,r.variant_json)
            if ok and type(d)=="table" and d.id==item then
                local plain=true
                for k in pairs(d) do if k~="id" then plain=false end end
                if plain then if match then return nil,"ambiguous" end;match=key end
            end
        end
    end
    return match,match and "exact_base_identity" or "identity_unavailable"
end
function M.Project(item,variant,metric,days)
    local context=M.Context();local header=B.Manifest();local r,why=B.Record(item,variant)
    local out={source='market_server',market=context,label=context.label,variant=variant,metric=metric or 'recent',record=r,why=why,header=header}
    out.scope=B.Scope();out.availability=B.Availability(item,variant)
    if not r and why=='variant_required' and out.scope and out.scope.type=='explicit_variants' then
        local variants=B.Variants(item or 0,1)
        if variants and #variants==0 then out.availability.state='outside_scope';out.why='outside_scope' end
    end
    if not r then return out end
    local history,historyWhy=B.History(item,variant,out.metric,{days=math.min(days or 14,60)})
    out.history,out.historyWhy=history,historyWhy
    if history then
        local series={points={},groups={},gaps=history.gaps,from=history.from,to=history.to,today=history.to,
            basis=history.basis,metric=out.metric,observations=0,observed_days=history.observed_days,external=true}
        for _,p in ipairs(history.points) do if p.v~=nil then series.points[#series.points+1]={day=p.from,price=p.v,kind='day',provenance=p.provenance,partial=p.partial,at=p.at,copper=p.copper,state=p.state} end end
        out.series=series
    end
    local f={external=true,item=item,compWhy='external_source',minWhy='unavailable',recentWhy='unavailable',mvalWhy='unavailable',histWhy='unavailable'}
    for _,entry in ipairs({{'min','minimum'},{'recent','recent'},{'mval','market'},{'hist','historical'}}) do
        local v,reason=B.Value(item,variant,entry[2]);f[entry[1]]=v;f[entry[1]..'Why']=reason
        if v then v.basis='Market server · '..header.pricing_algorithm..' · '..header.history_basis
            v.notes=r.current.coverage.priced_days_60<60 and {'sparse'} or {} end
    end
    if r.current.supply~=J.NULL then f.supply={items=r.current.supply,listings=r.current.listing_count,complete=r.current.complete,basis='Observed server listings, not demand or current local competition.'} end
    f.histDetail={n=r.current.coverage.priced_days_60};if not f.hist and header.pricing_algorithm=='twichui-pricing-v1' and r.current.coverage.priced_days_60<3 then f.histWhy='insufficient' end
    f.quality={level='limited',basis='Separate external listing evidence; local competition and selling safeguards are unchanged.',reasons={}}
    if header.synthetic then f.quality.reasons[#f.quality.reasons+1]={text='Synthetic fixture.'} end
    if not header.market.mapping_verified then f.quality.reasons[#f.quality.reasons+1]={text='Player-facing market mapping is unverified.'} end
    out.facts=f;return out
end
-- Dormant Advisor boundary: references only, never a local Facts snapshot or posting suggestion.
-- Summary coverage is independent and currently unavailable; this does not load anything.
function M.Evidence(item,variant)
    local a=B.Availability(item,variant)
    local out={api=1,role='external_evidence',source='market_server',tier=B.Status().summary and 'broad_summary' or 'detailed_history',
        state=a.state,included=a.included,summary_coverage=B.Status().summary and 'current_observed_exact_variants' or 'unavailable',native_identity_mapping='unavailable',local_competition=false,
        confidence=a.state=='priced' and 'limited' or 'insufficient',market_identity=B.Market(),generation=B.Status().generation,scope=B.Scope()}
    if a.included then
        out.recent=B.Value(item,variant,'recent');out.market=B.Value(item,variant,'market')
    end
    return out
end
function M.Rows(x,money)
    if not x.facts then return {} end
    local rows=W.Facts.Rows(x.facts,money)
    for _,row in ipairs(rows) do
        if row.id=='comp' then row.value='Local competition only';row.tip='Server observations do not establish live local competition.' end
        if x.header.pricing_algorithm=='asking-v1-provisional' then
            if row.id=='recent' then row.label='Recent asking mean · provisional'
            elseif row.id=='market' then row.label='Market reference · legacy mean'
            elseif row.id=='hist' then row.label='Historical reference · legacy mean' end
        end
    end
    return rows
end
function M.Open(item,variant)
    if not W.AuctionUI or not W.Int(item,1,W.MAX_ID) then return false end
    if not W.AuctionUI.Show('market') then return false end
    return W.AuctionUI.OpenMarket(item,{market=M.KEY,serverVariant=variant})
end
