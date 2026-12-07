# E-mails de Devise (mot de passe oublié, confirmation…) : même expéditeur, même habillage
# et mêmes helpers que les autres e-mails de l'application.
class DeviseMailer < Devise::Mailer
  default from: ENV.fetch("MAILER_FROM", "noreply@example.com")
  default template_path: "devise/mailer"
  layout "devise_mailer"
  helper :application # contact_email
end
