define(["ojL10n!resources/nls/generic"], function(Generic) {
  "use strict";

  const userListDetailsLocale = function() {
    return {
      root: {
        header: {
          userList: "User List",
          userID: "User ID",
          contact: "Contact Details",
          initials: "Initials",
          mapping: "Linked Account(s)",
          details: "User List Details",
          fullName: "Full Name",
          userName: "Username",
          userChannelType: "User Channel Type"
        },
        info: {
          recordNotFound: "No such record found."
        },
        generic: Generic
      },
      ar: true,
es: true,
pt: true,
      fr: true,
"zh-CN": true,
"zh-Hant": true,
      cs: true,
      sv: true,
      en: false,
      "en-us": false,
      el: true
    };
  };

  return new userListDetailsLocale();
});