# Aperçu des e-mails Devise en local : http://localhost:3000/rails/mailers/devise_mailer
class DeviseMailerPreview < ActionMailer::Preview
  def reset_password_instructions
    DeviseMailer.reset_password_instructions(User.first, "jeton-exemple")
  end

  def confirmation_instructions
    DeviseMailer.confirmation_instructions(User.first, "jeton-exemple")
  end

  def password_change
    DeviseMailer.password_change(User.first)
  end

  def email_changed
    DeviseMailer.email_changed(User.first)
  end
end
