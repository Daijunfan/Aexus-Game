// Implement the small publisher UI contract used by the game when hosted in a native window.
define("h5branding",[],function(){
  const emptySplash={create:()=>Promise.resolve(),setButtonCallback(){},setLoadProgress(){},destroy(){}};
  return {SplashLoader:{getInstance:()=>emptySplash},BrandingDomain:{Neutral:0},
    Utils:{getSourceSite:()=>"localhost",inGDGameZone:()=>false,getBrandingDomain:()=>0},
    Branding:{outGoingLinksAllowed:()=>false,openCampaignLink(){}}};
});
