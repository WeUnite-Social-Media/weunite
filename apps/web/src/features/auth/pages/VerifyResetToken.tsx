import { Button } from "@/shared/components/ui/button";
import {
  Card,
  CardContent,
  CardDescription,
  CardFooter,
  CardHeader,
  CardTitle,
} from "@/shared/components/ui/card";
import {
  Form,
  FormControl,
  FormDescription,
  FormField,
  FormItem,
  FormMessage,
} from "@/shared/components/ui/form";
import {
  InputOTP,
  InputOTPGroup,
  InputOTPSlot,
} from "@/shared/components/ui/input-otp";
import { useAuthMessages } from "@/features/auth/hooks/useAuthMessages";
import { useResendTimer } from "@/features/auth/hooks/useResendTimer";
import {
  clearPendingEmail,
  resolvePendingEmail,
} from "@/features/auth/lib/pendingEmailSession";
import { savePasswordResetSession } from "@/features/auth/lib/passwordResetSession";
import { verifyResetTokenSchema } from "@/features/auth/schemas/recovery.schema";
import { useAuthStore } from "@/features/auth/stores/useAuthStore";
import { zodResolver } from "@hookform/resolvers/zod";
import { ArrowLeft, Loader2 } from "lucide-react";
import { useEffect, useState } from "react";
import { useForm } from "react-hook-form";
import { useLocation, useNavigate } from "react-router-dom";
import { toast } from "sonner";
import z from "zod";

export function VerifyResetToken() {
  const form = useForm<z.infer<typeof verifyResetTokenSchema>>({
    resolver: zodResolver(verifyResetTokenSchema),
    defaultValues: {
      verificationToken: "",
    },
  });
  const { timer, canResend, startTimer } = useResendTimer();
  const { verifyResetToken } = useAuthStore();
  const location = useLocation();
  const navigate = useNavigate();
  // The e-mail comes from the router state, or from sessionStorage after a refresh.
  const [email] = useState(() =>
    resolvePendingEmail("verify-reset-token", location.state),
  );

  async function onSubmit(values: z.infer<typeof verifyResetTokenSchema>) {
    if (email) {
      const result = await verifyResetToken(values, email);
      if (result.success) {
        // E-mail and code go in the router state (and sessionStorage for a refresh), not in
        // the URL, so they stay out of the browser history, proxy logs and the Referer.
        const session = { email, code: values.verificationToken };
        savePasswordResetSession(session);
        clearPendingEmail("verify-reset-token");
        navigate("/auth/reset-password", { state: session });
      }
    } else {
      navigate("/auth/send-reset-password", { replace: true });
    }
  }

  // Opened without the e-mail of a recovery in progress (direct access, old link): start over.
  useEffect(() => {
    if (!email) {
      toast.error("Solicite um novo código para redefinir a senha");
      navigate("/auth/send-reset-password", { replace: true });
    }
  }, [email, navigate]);

  const handleResendCode = () => {
    startTimer();
  };

  useAuthMessages();

  if (!email) {
    return null;
  }

  return (
    <div className="flex items-center justify-center min-h-screen p-4">
      <Card className="w-[380px] max-w-full">
        <CardHeader className="space-y-2">
          <button
            type="button"
            className="flex items-center gap-1 text-sm text-muted-foreground hover:text-foreground cursor-pointer transition-colors"
            onClick={() => navigate("/auth/send-reset-password")}
          >
            <ArrowLeft size={16} /> Voltar
          </button>
          <div className="flex flex-col text-center space-y-2">
            <CardTitle className="text-2xl font-bold">
              Redefinição de senha
            </CardTitle>
            <CardDescription className="text-muted-foreground">
              Um código de seis digitos foi enviado ao seu e-mail
            </CardDescription>
          </div>
        </CardHeader>
        <CardContent className="pt-4">
          <Form {...form}>
            <form onSubmit={form.handleSubmit(onSubmit)} className="space-y-6">
              <FormField
                control={form.control}
                name="verificationToken"
                render={({ field }) => (
                  <FormItem className="w-full flex flex-col items-center">
                    <FormControl>
                      <InputOTP
                        maxLength={6}
                        aria-label="Código de verificação"
                        {...field}
                        className="w-full"
                      >
                        <InputOTPGroup className="justify-center">
                          <InputOTPSlot
                            index={0}
                            className="transition-all duration-300 h-12 w-12"
                          />
                          <InputOTPSlot
                            index={1}
                            className="transition-all duration-300 h-12 w-12"
                          />
                          <InputOTPSlot
                            index={2}
                            className="transition-all duration-300 h-12 w-12"
                          />
                          <InputOTPSlot
                            index={3}
                            className="transition-all duration-300 h-12 w-12"
                          />
                          <InputOTPSlot
                            index={4}
                            className="transition-all duration-300 h-12 w-12"
                          />
                          <InputOTPSlot
                            index={5}
                            className="transition-all duration-300 h-12 w-12"
                          />
                        </InputOTPGroup>
                      </InputOTP>
                    </FormControl>
                    <FormDescription className="text-center text-sm mt-2">
                      Digite o código enviado ao seu e-mail
                    </FormDescription>
                    <FormMessage />
                  </FormItem>
                )}
              />
              <Button
                type="submit"
                className="w-full"
                disabled={
                  form.formState.isSubmitting || !form.formState.isValid
                }
              >
                {form.formState.isSubmitting ? (
                  <>
                    <Loader2 className="animate-spin" aria-hidden="true" />
                    <span className="sr-only">Verificando...</span>
                  </>
                ) : (
                  "Verificar código"
                )}
              </Button>
            </form>
          </Form>
        </CardContent>
        <CardFooter className="flex justify-center border-t pt-4">
          <div className="text-sm text-center">
            <p>Não recebeu o código?</p>
            <Button
              variant="link"
              className="p-0 h-auto text-muted-foreground cursor-pointer"
              disabled={!canResend}
              onClick={handleResendCode}
            >
              {canResend ? "Reenviar código" : `Reenviar em ${timer}s`}
            </Button>
          </div>
        </CardFooter>
      </Card>
    </div>
  );
}
