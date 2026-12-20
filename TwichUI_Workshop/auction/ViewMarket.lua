-- Compatibility for existing history deep links. Market remains a data service;
-- its retired navigation destination never constructs a second research window.
local W=TwichUI.Workshop
local A,D=W.AuctionUI,W.AuctionMarketData
function A.OpenMarket(item,opt)
    if opt~=nil and type(opt)~="table" then return false end
    local context=D.Context(item,opt)
    if not context or not A.IsShown() then return false end
    -- Retain exact identity and source while deliberately dropping live/search
    -- transaction flags: a historical link must never query or buy an auction.
    return A.OpenBrowse(context.item,nil,{market=context.market,itemKey=context.itemKey,
        variant=context.variant,serverVariant=context.serverVariant,historyOnly=true})
end
